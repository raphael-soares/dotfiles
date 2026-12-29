import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { chmodSync, mkdirSync, mkdtempSync, readFileSync, realpathSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { dirname, join } from 'node:path'
import { test } from 'node:test'
import { fileURLToPath } from 'node:url'

const UI_CHECK = fileURLToPath(new URL('../.local/bin/ui-check', import.meta.url))
const EM = '\u2014'
const EN = '\u2013'

function git(cwd, ...args) {
  const r = spawnSync(
    'git',
    ['-c', 'user.name=t', '-c', 'user.email=t@t', '-c', 'commit.gpgsign=false', '-c', 'core.hooksPath=/dev/null', ...args],
    { cwd, encoding: 'utf8' },
  )
  assert.equal(r.status, 0, r.stderr)
}

function put(root, rel, content) {
  const file = join(root, rel)
  mkdirSync(dirname(file), { recursive: true })
  writeFileSync(file, content)
  return file
}

function tempDir() {
  return realpathSync(mkdtempSync(join(tmpdir(), 'ui-check-')))
}

// A git repo whose baseline commit holds `files`; later writes count as written lines.
function project(files = {}) {
  const root = tempDir()
  git(root, 'init', '-q')
  for (const [rel, content] of Object.entries(files)) put(root, rel, content)
  git(root, 'add', '-A')
  git(root, 'commit', '-q', '--allow-empty', '-m', 'base')
  return root
}

// Fake linter binary in <dir>/node_modules/.bin/<name>. `spec.messages` use ESLint's shape;
// "{cwd}" in a message becomes the directory the linter ran from.
function fakeLinter(dir, name, spec = {}) {
  const bin = put(dir, `node_modules/.bin/${name}`, `#!/usr/bin/env node
const spec = ${JSON.stringify(spec)}
const file = require('node:path').resolve(process.argv[process.argv.length - 1])
if (spec.sleep) Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, spec.sleep)
if (spec.marker) require('node:fs').writeFileSync(spec.marker, process.argv.slice(2).join(' '))
if (spec.rejects && process.argv.includes(spec.rejects)) {
  process.stderr.write("Invalid option '" + spec.rejects + "'\\n")
  process.exit(2)
}
if (spec.ignored) {
  if (process.argv.includes('--allow-empty-input')) process.stdout.write('[]')
  else process.stderr.write('AllFilesIgnoredError: All input files were ignored because of the ignore pattern.\\n')
  process.exit(process.argv.includes('--allow-empty-input') ? 0 : 78)
}
const messages = (spec.messages || []).map((m) => ({ severity: 2, ...m, message: m.message.replace('{cwd}', process.cwd()) }))
if (spec.stderr) process.stderr.write(spec.stderr + '\\n')
if (spec.stdout !== undefined) process.stdout.write(spec.stdout)
else if (${JSON.stringify(name)} === 'stylelint')
  process.stderr.write(JSON.stringify([{ source: file, warnings: messages.map((m) => ({ line: m.line, rule: m.ruleId, text: m.message, severity: 'error' })) }]))
else process.stdout.write(JSON.stringify([{ filePath: file, messages }]))
process.exit(spec.exit ?? (messages.length ? 1 : 0))
`)
  chmodSync(bin, 0o755)
}

function uiCheck(args, { env = {}, input } = {}) {
  const r = spawnSync(UI_CHECK, args, { encoding: 'utf8', env: { ...process.env, ...env }, input })
  assert.equal(r.status, 0, `exit ${r.status}: ${r.stderr}`)
  return r.stdout
}

const lintedProject = (files) => project({ 'eslint.config.mjs': 'export default []\n', 'package-lock.json': '{}', ...files })

test('lists ESLint problems on written lines only', () => {
  const root = lintedProject({ 'src/a.tsx': 'one\ntwo\nthree\n' })
  fakeLinter(root, 'eslint', {
    messages: [
      { line: 1, ruleId: 'no-restricted-syntax', message: 'old problem' },
      { line: 2, ruleId: 'no-restricted-syntax', message: 'Cor crua da paleta' },
    ],
  })
  const file = put(root, 'src/a.tsx', 'one\nTWO\nthree\n')

  const out = uiCheck(['edit', file])

  assert.equal(
    out,
    'ui-check: src/a.tsx: 1 problem(s) on lines you wrote\n' +
      'src/a.tsx:2 no-restricted-syntax: Cor crua da paleta\n' +
      '1 more problem(s) on lines you did not write\n',
  )
})

test('an untracked file counts every line as written', () => {
  const root = lintedProject()
  fakeLinter(root, 'eslint', { messages: [{ line: 1, ruleId: 'r', message: 'm' }] })
  const file = put(root, 'src/new.tsx', 'x\n')

  const out = uiCheck(['edit', file])

  assert.equal(out, 'ui-check: src/new.tsx: 1 problem(s) on lines you wrote\nsrc/new.tsx:1 r: m\n')
})

test('prints nothing when there is no problem', () => {
  const root = lintedProject()
  fakeLinter(root, 'eslint')
  const file = put(root, 'src/a.tsx', 'const a = 1\n')

  assert.equal(uiCheck(['edit', file]), '')
})

test('prints nothing when the only problems sit on lines the agent did not write', () => {
  const root = lintedProject({ 'src/a.tsx': 'one\ntwo\n' })
  fakeLinter(root, 'eslint', { messages: [{ line: 1, ruleId: 'r', message: 'old' }] })
  const file = put(root, 'src/a.tsx', 'one\nTWO\n')

  assert.equal(uiCheck(['edit', file]), '')
})

test('a parse error is listed wherever it sits', () => {
  const root = lintedProject({ 'src/a.tsx': 'one\ntwo\nthree\n' })
  fakeLinter(root, 'eslint', { messages: [{ line: 1, ruleId: null, fatal: true, message: 'Parsing error: x' }] })
  const file = put(root, 'src/a.tsx', 'one\ntwo\nTHREE\n')

  const out = uiCheck(['edit', file])

  assert.equal(out, 'ui-check: src/a.tsx: 1 problem(s) on lines you wrote\nsrc/a.tsx:1 eslint: Parsing error: x\n')
})

test('a missing ESLint binary gives one install line for the lockfile the project uses', async (t) => {
  for (const [lock, command] of [
    ['package-lock.json', 'npm ci'],
    ['pnpm-lock.yaml', 'pnpm install'],
    ['yarn.lock', 'yarn install'],
  ]) {
    await t.test(lock, () => {
      const root = project({ 'eslint.config.mjs': '', [lock]: '' })
      const file = put(root, 'src/a.tsx', 'x\n')

      assert.equal(uiCheck(['edit', file]), `ui-check: ESLint is not installed in ${root}: run ${command}\n`)
    })
  }
})

test('runs a hoisted ESLint binary from the nearest config directory', () => {
  const root = project({ 'package-lock.json': '', 'packages/web/eslint.config.mjs': '' })
  fakeLinter(root, 'eslint', { messages: [{ line: 1, ruleId: 'r', message: 'ran in {cwd}' }] })
  const file = put(root, 'packages/web/src/a.tsx', 'x\n')

  const out = uiCheck(['edit', file])

  assert.match(out, new RegExp(`packages/web/src/a.tsx:1 r: ran in ${root}/packages/web\n`))
})

test('flags a lint bypass without a reason on written lines', () => {
  const root = project()
  const file = put(
    root,
    'src/a.ts',
    [
      '// eslint-disable-next-line no-console',
      '// eslint-disable-next-line no-console -- api returns any',
      '/* eslint-disable */',
      '// @ts-ignore',
      '// @ts-nocheck',
      '// @ts-expect-error the lib types are wrong',
      '',
    ].join('\n'),
  )

  const out = uiCheck(['edit', file])

  assert.equal(
    out,
    'ui-check: src/a.ts: 4 problem(s) on lines you wrote\n' +
      'src/a.ts:1 ui-check/lint-bypass: fix the problem, or write after " -- " why the rule does not apply\n' +
      'src/a.ts:3 ui-check/lint-bypass: fix the problem, or write after " -- " why the rule does not apply\n' +
      'src/a.ts:4 ui-check/lint-bypass: fix the type, or use @ts-expect-error with the reason\n' +
      'src/a.ts:5 ui-check/lint-bypass: fix the type, or use @ts-expect-error with the reason\n',
  )
})

test('flags a dash between words in UI files and lets a lone dash value pass', () => {
  const root = project()
  const lines = [
    `<p>Salvar ${EM} agora</p>`,
    `toast('Erro ${EN} tente de novo')`,
    `// a ${EM} b`,
    `const vazio = '${EM}'`,
    `const outro = "${EM}"`,
    `<td>${EM}</td>`,
    `{valor ?? '${EM}'}`,
    '',
  ].join('\n')
  const ui = put(root, 'src/a.tsx', lines)
  const plain = put(root, 'src/b.ts', lines)

  const uiOut = uiCheck(['edit', ui])
  const plainOut = uiCheck(['edit', plain])

  const message = 'ui-check/dash: use a comma, a colon, parentheses or two sentences'
  assert.equal(
    uiOut,
    `ui-check: src/a.tsx: 3 problem(s) on lines you wrote\nsrc/a.tsx:1 ${message}\nsrc/a.tsx:2 ${message}\nsrc/a.tsx:3 ${message}\n`,
  )
  assert.equal(plainOut, '')
})

test('a file outside any git repository prints nothing', () => {
  const dir = tempDir()
  const file = put(dir, 'a.tsx', `<p>a ${EM} b</p>\n`)

  assert.equal(uiCheck(['edit', file]), '')
})

test('a path with spaces and accents maps its written lines', () => {
  const root = lintedProject({ 'src/Configurações da clínica.tsx': 'one\ntwo\n' })
  fakeLinter(root, 'eslint', {
    messages: [
      { line: 1, ruleId: 'r', message: 'old' },
      { line: 2, ruleId: 'r', message: 'new' },
    ],
  })
  const file = put(root, 'src/Configurações da clínica.tsx', 'one\nTWO\n')

  const out = uiCheck(['edit', file])

  assert.equal(
    out,
    'ui-check: src/Configurações da clínica.tsx: 1 problem(s) on lines you wrote\n' +
      'src/Configurações da clínica.tsx:2 r: new\n' +
      '1 more problem(s) on lines you did not write\n',
  )
})

test('a deleted or emptied file prints nothing', () => {
  const root = lintedProject({ 'src/gone.tsx': `<p>a ${EM} b</p>\n`, 'src/empty.tsx': 'x\n' })
  fakeLinter(root, 'eslint', { messages: [{ line: 1, ruleId: 'r', message: 'm' }] })
  rmSync(join(root, 'src/gone.tsx'))
  const emptied = put(root, 'src/empty.tsx', '')

  assert.equal(uiCheck(['edit', join(root, 'src/gone.tsx')]), '')
  assert.equal(uiCheck(['edit', emptied]), '')
})

test('an ESLint config error gives one line with its first stderr line', () => {
  const root = lintedProject()
  fakeLinter(root, 'eslint', { exit: 2, stdout: '', stderr: 'Oops: bad config\n    at stack (x.js:1)' })
  const file = put(root, 'src/a.tsx', 'x\n')

  assert.equal(uiCheck(['edit', file]), `ui-check: ESLint failed to run in ${root}: Oops: bad config\n`)
})

test('an eslintrc project is linted and its ignored-file notice is not a problem', () => {
  const root = project({ '.eslintrc.json': '{}', 'package-lock.json': '{}' })
  fakeLinter(root, 'eslint', {
    rejects: '--no-warn-ignored',
    messages: [
      { line: 1, ruleId: 'no-restricted-syntax', message: 'Cor crua da paleta' },
      { severity: 1, message: 'File ignored because of a matching ignore pattern. Use "--no-ignore" to override.' },
    ],
  })
  const file = put(root, 'src/a.tsx', 'x\n')

  assert.equal(
    uiCheck(['edit', file]),
    'ui-check: src/a.tsx: 1 problem(s) on lines you wrote\nsrc/a.tsx:1 no-restricted-syntax: Cor crua da paleta\n',
  )
})

test('an ESLint run past the timeout gives one line', () => {
  const root = lintedProject()
  fakeLinter(root, 'eslint', { sleep: 5000 })
  const file = put(root, 'src/a.tsx', 'x\n')

  const out = uiCheck(['edit', file], { env: { UI_CHECK_EDIT_TIMEOUT_MS: '500' } })

  assert.equal(out, `ui-check: ESLint timed out after 0.5 s in ${root}\n`)
})

test('lists at most 20 problems', () => {
  const root = lintedProject()
  const messages = Array.from({ length: 25 }, (_, i) => ({ line: i + 1, ruleId: 'r', message: `m${i + 1}` }))
  fakeLinter(root, 'eslint', { messages })
  const file = put(root, 'src/a.tsx', 'x\n'.repeat(25))

  const out = uiCheck(['edit', file]).split('\n')

  assert.equal(out[0], 'ui-check: src/a.tsx: 25 problem(s) on lines you wrote')
  assert.equal(out[20], 'src/a.tsx:20 r: m20')
  assert.equal(out[21], '5 more problem(s) not shown')
  assert.equal(out.length, 23)
})

test('runs stylelint on a stylesheet', () => {
  const root = project({ 'stylelint.config.mjs': '', 'package-lock.json': '' })
  fakeLinter(root, 'stylelint', {
    messages: [{ line: 1, ruleId: 'color-no-hex', message: 'Unexpected hex color "#fff" (color-no-hex)' }],
  })
  const file = put(root, 'src/a.css', 'a { color: #fff }\n')

  const out = uiCheck(['edit', file])

  assert.equal(out, 'ui-check: src/a.css: 1 problem(s) on lines you wrote\nsrc/a.css:1 color-no-hex: Unexpected hex color "#fff"\n')
})

test('a stylesheet the project tells stylelint to ignore prints nothing', () => {
  const root = project({ 'stylelint.config.mjs': '', 'package-lock.json': '' })
  fakeLinter(root, 'stylelint', { ignored: true })
  const file = put(root, 'dist/a.css', 'a { color: #fff }\n')

  assert.equal(uiCheck(['edit', file]), '')
})

test('a call without a file is a usage error', () => {
  const r = spawnSync(UI_CHECK, ['edit'], { encoding: 'utf8' })

  assert.equal(r.status, 2)
  assert.match(r.stderr, /usage: ui-check/)
})

// Fake type checker: prints `lines` and appends one line to `marker` per run.
function fakeTypeChecker(file, { lines = [], exit = lines.length ? 2 : 0, marker } = {}) {
  mkdirSync(dirname(file), { recursive: true })
  writeFileSync(
    file,
    `#!/usr/bin/env node
${marker ? `require('node:fs').appendFileSync(${JSON.stringify(marker)}, 'run\\n')` : ''}
process.stdout.write(${JSON.stringify(lines.map((l) => `${l}\n`).join(''))})
process.exit(${exit})
`,
  )
  chmodSync(file, 0o755)
}

function typedPackage(root, dir, scripts = {}) {
  put(root, `${dir}/tsconfig.json`, '{}')
  put(root, `${dir}/package.json`, JSON.stringify({ name: 'p', private: true, scripts }))
}

test('types runs the type-check script and keeps the errors of the given files', () => {
  const root = project()
  typedPackage(root, '.', { 'type-check': 'node check.cjs' })
  fakeTypeChecker(join(root, 'check.cjs'), {
    lines: ["src/a.tsx(3,5): error TS2322: Type 'x' is not assignable.", 'src/other.tsx(1,1): error TS1005: y'],
  })
  const file = put(root, 'src/a.tsx', 'x\n')
  put(root, 'src/other.tsx', 'x\n')

  const out = uiCheck(['types', file])

  assert.equal(out, "ui-check: type errors in files you edited: 1\nsrc/a.tsx:3 TS2322: Type 'x' is not assignable.\n")
})

test('types prefers the typecheck script, then type-check, then check:types', async (t) => {
  for (const [scripts, winner] of [
    [{ typecheck: 'node one.cjs', 'type-check': 'node two.cjs' }, 'TS1'],
    [{ 'type-check': 'node two.cjs', 'check:types': 'node three.cjs' }, 'TS2'],
  ]) {
    await t.test(Object.keys(scripts)[0], () => {
      const root = project()
      typedPackage(root, '.', scripts)
      for (const [name, code] of [['one', 'TS1'], ['two', 'TS2'], ['three', 'TS3']])
        fakeTypeChecker(join(root, `${name}.cjs`), { lines: [`a.ts(1,1): error ${code}: from ${name}`] })
      const file = put(root, 'a.ts', 'x\n')

      const out = uiCheck(['types', file])

      assert.match(out, new RegExp(`^a.ts:1 ${winner}: `, 'm'))
    })
  }
})

test('types falls back to a local vue-tsc, then to tsc', async (t) => {
  for (const [bins, winner] of [
    [['vue-tsc', 'tsc'], 'vue-tsc'],
    [['tsc'], 'tsc'],
  ]) {
    await t.test(bins.join(','), () => {
      const root = project()
      typedPackage(root, '.')
      for (const bin of bins)
        fakeTypeChecker(join(root, 'node_modules/.bin', bin), {
          lines: [`\u001b[96ma.vue\u001b[0m:2:7 - \u001b[91merror\u001b[0m TS2339: from ${bin}`],
        })
      const file = put(root, 'a.vue', 'x\n')

      const out = uiCheck(['types', file])

      assert.equal(out, `ui-check: type errors in files you edited: 1\na.vue:2 TS2339: from ${winner}\n`)
    })
  }
})

test('types ignores files that are not type checked', () => {
  const root = project()
  const marker = join(root, 'ran')
  typedPackage(root, '.', { typecheck: 'node check.cjs' })
  fakeTypeChecker(join(root, 'check.cjs'), { lines: ['a.css(1,1): error TS1: x'], marker })

  const out = uiCheck(['types', put(root, 'a.css', 'x\n'), put(root, 'b.qml', 'x\n')])

  assert.equal(out, '')
  assert.equal(spawnSync('test', ['-e', marker]).status, 1)
})

test('types runs each project once and reports its errors', () => {
  const root = project()
  const marker = join(root, 'ran')
  for (const pkg of ['web', 'admin']) {
    typedPackage(root, `packages/${pkg}`, { typecheck: 'node check.cjs' })
    fakeTypeChecker(join(root, `packages/${pkg}/check.cjs`), { lines: [`src/a.tsx(1,1): error TS1: in ${pkg}`], marker })
  }
  const files = ['web', 'admin'].flatMap((pkg) => [put(root, `packages/${pkg}/src/a.tsx`, 'x\n'), put(root, `packages/${pkg}/src/b.tsx`, 'x\n')])

  const out = uiCheck(['types', ...files])

  assert.equal(
    out,
    'ui-check: type errors in files you edited: 2\npackages/admin/src/a.tsx:1 TS1: in admin\npackages/web/src/a.tsx:1 TS1: in web\n',
  )
  assert.equal(readFileSync(marker, 'utf8'), 'run\nrun\n')
})

test('types says so when the type check fails without type errors', () => {
  const root = project()
  typedPackage(root, '.', { typecheck: 'node check.cjs' })
  fakeTypeChecker(join(root, 'check.cjs'), { lines: ['error: tsconfig.json is broken'], exit: 1 })

  const out = uiCheck(['types', put(root, 'a.ts', 'x\n')])

  assert.equal(out, `ui-check: type check failed to run in ${root}: error: tsconfig.json is broken\n`)
})

function claudeHook(event, payload, runtime) {
  return uiCheck(['claude', event], { env: { XDG_RUNTIME_DIR: runtime }, input: JSON.stringify(payload) })
}

test('claude post-tool-use returns the report as additional context', () => {
  const root = project()
  const file = put(root, 'src/a.tsx', `<p>a ${EM} b</p>\n`)

  const out = claudeHook('post-tool-use', { session_id: 's1', cwd: root, tool_name: 'Write', tool_input: { file_path: file } }, tempDir())

  assert.deepEqual(JSON.parse(out), {
    hookSpecificOutput: {
      hookEventName: 'PostToolUse',
      additionalContext: `ui-check: src/a.tsx: 1 problem(s) on lines you wrote\nsrc/a.tsx:1 ui-check/dash: use a comma, a colon, parentheses or two sentences\n`,
    },
  })
})

test('claude post-tool-use steps aside only for a project hook on edits in .claude/settings.json', async (t) => {
  for (const [settingsFile, matcher, expectOutput] of [
    ['.claude/settings.json', 'Edit|Write', false],
    ['.claude/settings.json', '*', false],
    ['.claude/settings.json', 'Bash', true],
    ['.claude/settings.local.json', 'Edit|Write', true],
  ]) {
    await t.test(`${settingsFile} ${matcher}`, () => {
      const root = project({
        [settingsFile]: JSON.stringify({ hooks: { PostToolUse: [{ matcher, hooks: [{ type: 'command', command: 'x' }] }] } }),
      })
      const file = put(root, 'src/a.tsx', `<p>a ${EM} b</p>\n`)

      const out = claudeHook('post-tool-use', { session_id: 's1', cwd: root, tool_name: 'Edit', tool_input: { file_path: file } }, tempDir())

      assert.equal(out !== '', expectOutput)
    })
  }
})

test('claude stop blocks once with the type errors of the files the session edited', () => {
  const root = project()
  typedPackage(root, '.', { typecheck: 'node check.cjs' })
  fakeTypeChecker(join(root, 'check.cjs'), { lines: ['src/a.tsx(1,1): error TS2322: bad'] })
  const runtime = tempDir()
  const file = put(root, 'src/a.tsx', 'x\n')
  claudeHook('post-tool-use', { session_id: 's1', cwd: root, tool_name: 'Write', tool_input: { file_path: file } }, runtime)

  const retry = claudeHook('stop', { session_id: 's1', cwd: root, stop_hook_active: true }, runtime)
  const first = claudeHook('stop', { session_id: 's1', cwd: root, stop_hook_active: false }, runtime)
  const again = claudeHook('stop', { session_id: 's1', cwd: root, stop_hook_active: false }, runtime)

  assert.equal(retry, '')
  assert.deepEqual(JSON.parse(first), {
    decision: 'block',
    reason: 'ui-check: type errors in files you edited: 1\nsrc/a.tsx:1 TS2322: bad\nFix these type errors before you finish.',
  })
  assert.equal(again, '')
})

test('claude stop does not type check when no UI file was edited', () => {
  const root = project()
  const marker = join(root, 'ran')
  typedPackage(root, '.', { typecheck: 'node check.cjs' })
  fakeTypeChecker(join(root, 'check.cjs'), { lines: ['src/util.ts(1,1): error TS2322: bad'], marker })
  const runtime = tempDir()
  const file = put(root, 'src/util.ts', 'x\n')
  claudeHook('post-tool-use', { session_id: 's1', cwd: root, tool_name: 'Write', tool_input: { file_path: file } }, runtime)

  const out = claudeHook('stop', { session_id: 's1', cwd: root, stop_hook_active: false }, runtime)

  assert.equal(out, '')
  assert.equal(spawnSync('test', ['-e', marker]).status, 1)
})
