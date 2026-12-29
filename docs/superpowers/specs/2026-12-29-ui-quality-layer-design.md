# UI quality layer

## Intent

Agents that build screens for Raphael invent components and props, drift from
the screen patterns of the project and write copy that reads like AI. He ends
up reviewing every screen point by point. Research (sessions of 2026-12-28)
points the same way everywhere: documentation alone does not hold an agent to
a pattern. What works is a lint error returned to the agent in the same turn,
naming what to use instead, plus a ready file to copy rather than rules in
prose.

This is the second of two fronts. The first moved the setup to English
(`2026-12-28-english-setup-design.md`); this one is written on top of it.

The design has two layers. What holds for any interface lives in the dotfiles;
what belongs to a company or a project lives in that project's repository. The
global layer sets the process and a quality floor. The project layer brings
the design system, and wins whenever the two disagree.

## Goals

- Any screen work, in any stack, follows one process: brief, screen type,
  sketch with real component names, states, code, look at it, review.
- After every edit, the agent gets the project's own lint errors for the lines
  it wrote, in the same turn, in omp and in Claude Code, without a personal
  file in a company repository.
- After a turn that touched UI files, the agent gets the type errors of the
  files it edited (this is what catches an invented prop) and fixes them.
- UI copy has written rules per kind of text, with examples in pt-BR and in
  English, the two languages of Raphael's interfaces.
- Project pieces stop being installed as global: the Unimed skill, agent and
  MCP, and the generic `shadcn-ui` skill.
- TEAjudo's project layer gets the two pieces it lacks: a reference file per
  screen type in its `design-system` skill, and its banned words as lint
  (issue TEAjudo/teajudo#804).

## Non-goals

- Unimed fixes (manifest publishing of `@unimedsc/ui`, an MCP test in its
  release, the lint gaps). Raphael chose to keep those as conversation only.
- A fixed-prompt evaluation that measures the improvement. It can come once the
  layer exists.
- Any rule about how a screen looks. Tokens, colours, spacing, components and
  layout are the project's.
- Lint for desktop stacks (egui, GTK, QML). There the global layer is the skill,
  the reviewer and the copy cards; clippy per edit is too slow to help.

## Anti-goals

- A third source of truth. The global layer never carries a design system, a
  component list or a Tailwind rule set; that is approach B, rejected.
- A global aesthetic. Generic UI skills give every project the same look (the
  "LLM UI smells" thread). The baseline for projects without a design system is
  the platform's own guidelines, not a style of ours.
- A check the agent can silence. `eslint-disable` without a written reason and
  `@ts-ignore` are errors of the global check itself.
- A loop. The end-of-turn type check feeds back at most twice per user prompt.

## Constraints

- omp loads global extensions from `~/.omp/agent/extensions` (dotter links
  `ai/.omp/agent/extensions`); `pi.on("tool_result")` can return
  `additionalContext`; `session_stop` (main session only) can return
  `{ continue: true, additionalContext }`; `input` fires once per submitted
  prompt with `source` `"interactive"` or `"rpc"`, never for synthetic
  continuations (`omp://extensions.md`).
- Claude Code reads hooks from `ai/.claude/settings.json` (today `PreToolUse`
  and `SessionStart` only). Its `PostToolUse` hook returns
  `hookSpecificOutput.additionalContext`; its `Stop` hook can return
  `decision: "block"` with a reason, and sends `stop_hook_active` on the retry.
- Unimed apps that installed `@unimedsc/ui` get their own skill, reviewer and
  `.mcp.json` from `unimedsc-ui sync`, and a Claude Code edit hook in
  `.claude/settings.json` (`scripts/lint-pos-edicao.mjs`). omp reads a root
  `.mcp.json` as a fallback, so removing the global MCP keeps the MCP in those
  apps.
- TEAjudo frontend: Next 15, Tailwind 3, ESLint 9 flat config
  (`eslint.config.mjs` importing `eslint-ui-rules.mjs`), `type-check` script
  (`tsc --noEmit`). Its repo convention is Portuguese. Work there starts from
  issue #804 and closes it from the PR.
- Raphael's own interfaces: seedfast and syncfast are egui desktop apps with
  English UI text and GUI tests through the accessibility tree
  (`egui_kittest`); Noctalia plugins are QML.
- No em dash or en dash in any text Raphael reads (AGENTS.md). TEAjudo uses a
  lone "\u2014" as the value of an empty field, and that must keep passing.

## Approaches

What runs after each edit was the open choice.

- **A. The project's lint plus two global rules (chosen).** The check finds the
  nearest ESLint and stylelint config, runs them on the edited file only, and
  returns the problems on lines the agent wrote. It adds two rules that hold
  anywhere: no lint bypass without a reason, no dash inside UI sentences. At the
  end of a turn that touched UI files, it runs the project's type check once and
  returns the errors of the edited files. Cost: a project without UI rules of
  its own only gets the two rules and the type errors.
- **B. A + a global Tailwind rule set** (raw palette colours, arbitrary values,
  shadows) in every web project. Rejected: it duplicates TEAjudo's rules,
  fights Unimed's, fits Tailwind only, and becomes a third source of truth.
- **C. Instructions and the gate only.** Rejected: it is what fails today; the
  agent learns about the error at pre-push, with several screens already wrong.

Raphael picked A.

## Design

### Pieces

| Piece | Where | Replaces |
|---|---|---|
| `ui-check` (shared core) | `ai/.local/bin/ui-check` | nothing |
| omp extension | `ai/.omp/agent/extensions/ui-check.ts` | nothing |
| Claude Code hooks | `ai/.claude/hooks/ui-check-edit.sh`, `ai/.claude/hooks/ui-check-stop.sh`, registered in `ai/.claude/settings.json` | nothing |
| Skill `interface` | `ai/skills/interface/SKILL.md` | the global `padrao-de-tela` |
| Agent `screen-reviewer` | `ai/.omp/agent/agents/screen-reviewer.md`, `ai/.claude/agents/screen-reviewer.md` | the global `revisor-de-experiencia` |
| UI copy cards | `ai/skills/user-facing-text/ui-copy.md` | nothing |
| `project-init` project layer | `ai/skills/project-init/SKILL.md` | nothing |

### `ui-check`, the shared core

One Node script (ESM, no dependencies, Node 22 as installed by mise), so the
omp extension and the Claude Code hooks run the same code.

`ui-check edit <file>`:

1. **Project.** Walk up from the file to the git root. The nearest directory
   with an ESLint config (`eslint.config.{js,mjs,cjs,ts,mts,cts}` or
   `.eslintrc*`) is the lint root. Same walk for stylelint
   (`stylelint.config.*`, `.stylelintrc*`), used only for `.css`, `.scss`,
   `.vue` and `.svelte`.
2. **Run.** The project's local binary, looked up in `node_modules/.bin` from
   the lint root up to the git root (workspaces hoist it), never `npx`:
   `eslint --format json --no-warn-ignored <file>`, cwd at the lint root.
   Timeout 30 s. Binary missing: one line saying the lint is not installed in
   that root and which install command the project uses; the omp extension
   shows it once per session and root.
3. **Written lines.** Keep the problems on lines added or changed against
   `HEAD` (`git diff -U0 HEAD -- <file>`; untracked file: every line). Problems
   on other lines are counted, not listed. This matches the gates, which charge
   written lines only, and keeps an old Vuetify file from flooding the agent.
4. **Global rules**, on written lines only:
   - In any JS, TS, Vue or Svelte file: `eslint-disable` in any form without a
     ` -- <reason>` part, `@ts-ignore`, `@ts-nocheck`. Message: fix the
     problem, or write why the rule does not apply after ` -- `.
   - In UI files (`.tsx`, `.jsx`, `.vue`, `.svelte`, `.astro`, `.html`,
     `.qml`): an em dash or en dash with text on both sides inside one line
     ("Salvar \u2014 agora", "Erro \u2013 tente"), comments included, since the
     dash rule of AGENTS.md covers every text. A line regex is enough. A lone
     dash as a value passes (`"\u2014"`, `>\u2014<`, `?? '\u2014'`). Message:
     use a comma, a colon, parentheses or two sentences.
5. **Output.** Plain text for the agent: a first line with the file and the
   count, then up to 20 lines `path:line rule: message`, then "N more problems
   on lines you did not write". Nothing at all when there is no problem. Exit
   code 0 unless `ui-check` itself fails.

`ui-check types <file>...`:

- Only `.ts`, `.tsx`, `.mts`, `.cts`, `.vue` and `.svelte` files are taken.
- Group the files by the nearest directory with a `tsconfig.json` and a
  `package.json`. Per group, the command is the first that exists: script
  `typecheck`, `type-check` or `check:types` (`npm run -s <script>`), local
  `vue-tsc --noEmit`, local `tsc --noEmit`. Timeout 180 s.
- Parse `path(line,col): error TSnnnn: message` and the `path:line:col` form,
  keep errors in the given files, print them in the same format as `edit`.

### omp extension `ui-check.ts`

- On `tool_result` of `edit`, `write` and `ast_edit` that is not an error: for
  each edited path that `ui-check` handles, run `ui-check edit` and return its
  output as `additionalContext`. The edit itself is never reverted.
- Skip a repository that ships its own omp edit hook (a file in
  `<root>/.omp/hooks/post/`).
- Remember the files edited since the last type check. On `session_stop`, if
  any of them is a UI file (`.tsx`, `.jsx`, `.vue`, `.svelte`), run
  `ui-check types` on the remembered files and clear the set; with errors,
  return `{ continue: true, additionalContext: <errors> }`. At most two such
  continuations per user prompt; the counter resets on `input`. A round that
  finds nothing lets the session stop. Subagent sessions get the edit check
  only (`session_stop` does not fire for them); the gate covers their types.

### Claude Code hooks

- `ui-check-edit.sh`, `PostToolUse`, matcher `Edit|Write|MultiEdit`: reads the
  hook JSON, runs `ui-check edit` on `tool_input.file_path`, appends the file to
  a list keyed by `session_id` in `${XDG_RUNTIME_DIR:-/tmp}/ui-check-$UID/`,
  returns the output as `additionalContext`. It skips a project whose
  committed `.claude/settings.json` (not `settings.local.json`) has a
  `PostToolUse` entry whose matcher covers `Edit` or `Write`: Unimed apps keep
  `lint-pos-edicao.mjs` there, and the two would report the same errors twice.
  A `PostToolUse` hook on other tools does not count.
- `ui-check-stop.sh`, `Stop`: unless `stop_hook_active`, runs `ui-check types`
  on the session's list and clears it; with errors, returns
  `decision: "block"` and the errors as the reason. One round, which is what
  `stop_hook_active` gives.

### Skill `interface`

Process for any new or changed screen, component, dialog, form, list, window or
panel, in any stack. It does not depend on language or framework. Short (target
under 120 lines). The steps, in order:

1. **Brief:** who uses it, to do what, with which data, and who may do what.
2. **Project layer:** look for the project's design system (a skill about it,
   the pointer in `CLAUDE.md` or `AGENTS.md`, `docs/design-system.md`,
   `docs/PADROES-DE-TELA.md`, a package MCP). If there is one, it wins over
   this skill: follow its screen-type table and copy its reference file.
3. **Screen type** in one sentence, from the project's list.
4. **Sketch in text** with the real name of every component. A component the
   project does not have does not exist: generalize the nearest one instead of
   creating a parallel one.
5. **States:** loading, empty, empty because of a filter, error, no permission
   where it applies, and long, dense data.
6. **Code.** The edit check's errors are fixed before the next file; never
   silenced.
7. **Look at it,** at most three rounds of look and fix, with long and dense
   data. Web: 375 px and 1280 px, through the project's screenshot script when
   it has one (`scripts/prints` in TEAjudo), else the omp browser. Desktop: the
   project's accessibility-tree tests (`egui_kittest`) and a `computer`
   screenshot of the running app.
8. **Review** with `screen-reviewer`, or with the project's own reviewer when it
   has one.

Baseline when the project has no design system: dense application screens, not
landing pages; the platform's guidelines (GNOME HIG and Adwaita for GTK, the
repository's own theme and widget module for egui, the shell's widgets for
Noctalia, the project's component library defaults for web); one primary action
per view; text per the UI copy cards.

### Agent `screen-reviewer`

Read-only (read, grep, glob, find, and screenshots through the browser or
`computer`). Checks, with `path:line` and a severity per finding: the states of
step 5, hierarchy (one primary action), touch targets of at least 44 px on
touch screens, text against the UI copy cards and the project's vocabulary,
components that exist in the project, the reference file followed, nothing
scrolling sideways at 375 px. It never edits. One file for omp and Claude Code
when one frontmatter serves both; otherwise two files with the same body.

### UI copy cards

`user-facing-text` already covers UI text; it gains `ui-copy.md`, linked from
its SKILL.md, and its description names UI copy in pt-BR and English. One card
per kind of text: button, field label and help, placeholder, error, empty,
empty because of a filter, confirmation of a destructive action, warning,
success, loading. Each card: the rule in English, as controlled-language rules
(what the sentence must say and in which order), then Ruim/Bom in pt-BR and
Bad/Good in English. Sources: TEAjudo `docs/design-system.md` (form, states and
vocabulary sections), the Unimed "Escrita" page in
`~/Code/Unimed/frontend-template/packages/ui` on arch, and the gov.br design
system microcopy guide. A company's vocabulary stays in its repository.

### `project-init`

When the repository has a UI, the base it builds includes the project layer:
where the design guide lives, a screen-type table with a reference file per
type (filled as screens exist), where the project's UI lint rules go, and the
UI vocabulary in the `CONTEXT.md` glossary.

### Global rules

`ai/AGENTS.md`, "Work" section: the line "New UI follows the visual pattern the
system already has. A Vue screen follows..." becomes: any screen work goes
through the `interface` skill, and the project's design system wins over it.

### What leaves the global setup

- `ai/skills/padrao-de-tela` (symlink into the Unimed package).
- `ai/.omp/agent/agents/revisor-de-experiencia.md` and
  `ai/.claude/agents/revisor-de-experiencia.md` (symlinks into the package).
- `ai/.local/bin/unimedsc-ui-mcp`, the `unimedsc-ui` entry of
  `ai/.omp/agent/mcp.json`, and the `claude mcp add unimedsc-ui` step of
  `ai/manual.sh`.
- `ai/skills/shadcn-ui`. The shadcn and shadcn-vue projects ship their own
  skills, installed per project.
- The cached copy `~/.local/share/unimedsc-ui` on fedora and arch.
- `vuetify-mcp` stays: five Unimed apps are still on Vuetify.

### TEAjudo (TEAjudo/frontend, issue TEAjudo/teajudo#804)

In Portuguese, the repository's convention. Branch and PR carry #804; the PR
says `Closes TEAjudo/teajudo#804`.

- **`design-system` skill:** the table gains a column with the reference file
  per screen type (list, detail, configuration, form, shell). Each file is a
  real screen that passes the lint and follows its section of the guide; the PR
  lists the picks for Raphael to check. "Leia o guia inteiro, ele é curto"
  (the guide has 447 lines) becomes "leia a seção do tipo, abra o arquivo de
  referência e comece dele". "Antes de entregar, rode `npx eslint`" becomes a
  line saying the lint runs on every edit and its errors are fixed before the
  next file.
- **Banned words as lint**, in `eslint-ui-rules.mjs`, with the mechanism the
  file already uses (`no-restricted-syntax` selectors), for JSX text and for
  string literals in visible-text props (`label`, `placeholder`,
  `aria-label`, `description`) in `src/app/**` and `src/components/features/**`:
  - these rows of "Palavras que saem", as whole phrases, case- and
    accent-insensitive, each message naming the replacement from the table and
    pointing at section 12: autorização de pacote, autorização direta, código
    do executante, código do prestador, encaminhado, glosado, guia da
    operadora, guia TISS, modelo de pacote, Não cliente, operadora cliente,
    override, pacote contratado, pagador, Pelo TEAjudo, Pendente de envio,
    preço da relação, preço do particular, reivindicar, remessa, Solicitação
    TISS, tabela de valores, tabela do convênio, workspace. These are the rows
    with an empty Exceção column whose "Sai" has no qualifier in parentheses.
    The list is written in the rule file, not parsed from the guide;
  - button text that is only "OK", "Sim" or "Confirmar" (guide line 269).
  The other rows depend on the side of the screen and stay in PR review. The
  guide marks in the table which rows the lint checks, so a new row is added to
  both places in the same PR.
- **Tests** for the new selectors with ESLint's `Linter` in Vitest, covering a
  banned word, the same word inside an identifier or a route (passes), and the
  button cases.
- `workflow.json`: the reason under `not_applicable.terms` says the banned words
  are ESLint rules in the `static` block.

### Rollout

1. dotfiles PR; `dotter deploy` on fedora and arch; delete
   `~/.local/share/unimedsc-ui` on both; new omp sessions load the extension.
2. TEAjudo/frontend PR closing #804, through the gate and CI.
3. seedfast and syncfast `AGENTS.md` still name `comentarios` and `testes`; each
   repo gets the new names (`code-comments`, `writing-tests`).

## Acceptance

- `node --test` for `ui-check` against fixture projects:
  - an ESLint error on a written line is listed; one on an untouched line is
    only counted;
  - a missing local ESLint gives the install line, not a crash;
  - `eslint-disable-next-line x` is flagged, `eslint-disable-next-line x --
    reason` passes, `@ts-ignore` is flagged;
  - "Salvar \u2014 agora" and "Erro \u2013 tente" in a `.tsx` are flagged; `"\u2014"`,
    `>\u2014<` and `?? '\u2014'` pass;
  - `types` keeps only errors of the given files.
- The omp extension's decision logic is tested the way
  `ai/tests/gate-workflow.test.ts` tests `gate-workflow.ts`, including the two-round
  limit and the skip for a repo with its own post hook.
- Live, in a TEAjudo/frontend worktree on omp: an edit that adds `bg-red-500`
  to a page brings the project's message back in the same turn; a turn that
  passes a non-existent prop to a component ends with a follow-up listing the
  type error.
- Live, in the Unimed template on arch, in Claude Code: the project's own hook
  reports, the global one stays silent.
- The edit check on a TEAjudo page takes under 10 s; the measured time goes in
  the PR.
- After deploy, no global skill, agent or MCP points into
  `~/.local/share/unimedsc-ui`, and `tests/machines.sh fedora` and `arch` pass.

## Left to the builder

- The exact regexes, the output wording and the file extensions beyond the
  lists above.
- How the omp extension reads the edited paths from each tool's input.
- The reference file per screen type in TEAjudo, listed in the PR.
- The wording of the copy cards and of the `interface` skill, within the steps
  above.
- Whether `screen-reviewer` is one file or two.

## Calls made while writing (builder check)

- Type check at the end of the turn goes through omp's `session_stop`, not
  `agent_end` plus a new message: it is the stop hook omp offers, and it keeps
  the continuation inside the same prompt.
- The dash rule covers comments in UI files too, with a line regex; AGENTS.md
  bans the dash in every text.
- ESLint's binary is looked up from the lint root up to the git root.
- Claude Code: only a committed `PostToolUse` hook on `Edit` or `Write` makes
  the global edit hook step aside.
- TEAjudo banned words: the 24 rows listed above, written in the rule file.
- `title` is left out of the checked props, since TEAjudo bans `title=`.
