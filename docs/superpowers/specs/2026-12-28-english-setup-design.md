# English setup

## Intent

Raphael talks to agents in Portuguese and most of the systems he works on are in
Portuguese, but he wants his own setup in one language: English. Today the
global agent rules say "everything you produce is in English" while the rules
themselves, 17 of 20 skills, the workflow scripts and their labels are in
Portuguese. The mix is the problem; this change removes it.

This is the first of two fronts. The second, a global UI quality layer, is
designed separately and builds on top of this one, already in English.

## Goals

- Every file of the setup in `~/.dotfiles/ai` (rules, skills, agents, prompts,
  hooks, extensions, scripts, tests, docs) reads in English, names included.
- The workflow contract (`ficha.json`, its keys, the workflow labels and the
  permanent milestone) is in English in every repo that uses it.
- The language rule itself is rewritten so it says what Raphael wants (below).

## Non-goals

- Translating old specs in `docs/superpowers/specs/`. They record decisions as
  they were made.
- Translating code of repos that already have a language convention (Unimed,
  TEAjudo). Their code, scripts, CI workflow names and issue text stay.
- The skills and pieces that front two removes from the global setup:
  `padrao-de-tela`, `revisor-de-experiencia`, `unimedsc-ui-mcp`, `shadcn-ui`.
  They are not translated here. The two that are symlinks into the Unimed
  package are not ours and stay as they are; in the two we own, only references
  to renamed names are updated, so nothing points at a dead name.

## Anti-goals

- A compatibility layer. No old command names as aliases, no reading both old
  and new `ficha.json` keys. One cutover, every caller migrated.
- Losing Portuguese where the output is Portuguese. Skills that produce
  Portuguese text keep their Portuguese examples (see Language rule).

## Language rule (replaces the "Idioma" section of `ai/AGENTS.md`)

- The setup is in English: instructions, skills and their names, agents, hooks,
  prompts, configuration, scripts and their messages, the workflow contract.
- The conversation with Raphael stays in Portuguese.
- When a skill produces Portuguese text (UI copy, messages to people, quizzes),
  its instructions are in English and its before/after examples stay in
  Portuguese.
- Code in new repos and personal repos is in English. Only Brazilian business
  domain terms stay in Portuguese: `isMedicoActive`, `findGuiaByBeneficiario`,
  `CoparticipacaoService`. Technical words stay English (`Repository`,
  `isActive`), never `Repositorio` or `ativo`.
- A repo with an established language convention keeps it.

The "Escrita" rules (no em or en dashes, no marketing words) keep their meaning
and are restated in English.

## Approaches

- **One cutover (chosen by Raphael).** One dotfiles PR with all text and all
  renames, plus one PR per TEAjudo repo for the contract, merged together, then
  the label and milestone renames. Faster, one switch; the cost is a large diff
  where a translation slip can hide next to a key rename.
- Two dotfiles PRs, text first and renames second. Smaller reviews; rejected by
  Raphael in favour of a single switch.
- Translate files as they get touched. Rejected: keeps the mix for months.

## Renames

### Skills (directory and `name:`)

| Old | New |
|---|---|
| `cofre` | `vault` |
| `comentarios` | `code-comments` |
| `discussao` | `discussion` |
| `mensagem-pro-usuario` | `user-facing-text` |
| `midia` | `media` |
| `questionario` | `quiz` |
| `testes` | `writing-tests` |

Supporting files follow: `questionario/estilo-marisangila.md` becomes
`quiz/marisangila-style.md`, `swagger/scripts/auditar.py` becomes
`swagger/scripts/audit.py`. Skills already named in English keep their name.

### Commands, extensions, files

| Old | New |
|---|---|
| `ai/.local/bin/fila` | `queue` |
| `ai/.local/bin/quadro` | `board` |
| `ai/.local/bin/fluxo-desvio` | `workflow-drift` |
| `ai/.local/bin/omp-agendado-personal` | `omp-scheduled-personal` |
| `ai/.omp/agent/extensions/visivel.ts` (tool `visivel`) | `visible.ts` (tool `visible`) |
| `ai/.omp/agent/extensions/portao-fluxo.ts` | `gate-workflow.ts` |
| `ai/.omp/sem-humano.md` | `no-human.md` |
| `ai/docs/portao.md` | `gate.md` |
| `ai/docs/fluxo-repos.txt` | `workflow-repos.txt` |
| `ai/tests/test_fila.py`, `test_quadro.py`, `portao-fluxo.test.ts` | `test_queue.py`, `test_board.py`, `gate-workflow.test.ts` |

`pr-watch` keeps its name. Internal identifiers, messages and comments of these
scripts move to English too.

### Workflow contract

The file `ficha.json` becomes `workflow.json`. Keys:

| Old | New |
|---|---|
| `fila` | `queue` |
| `integracao` | `integration` |
| `producao` | `production` |
| `portao` | `gate` |
| `rapido` | `fast` |
| `prova` | `proof` |
| `nao_se_aplica` | `not_applicable` |
| `pendente` | `pending` |
| `extras` | `extras` |
| `prefixo_de_skill` | `skill_prefix` |
| `quadro` | `board` |
| `repos` | `repos` |

### Gate interface

The gate is the contract between `workflow-drift` and each repo's gate script.
Its interface moves to English (Raphael's call); the inside of TEAjudo's gate
scripts stays Portuguese, as repo code.

| Old | New |
|---|---|
| `scripts/portao` | `scripts/gate` |
| `--blocos` | `--blocks` |
| `--so` | `--only` |
| `scripts/excecoes-do-portao.tsv` | `scripts/gate-exceptions.tsv` |

Block names: `formato` → `format`, `estatica` → `static`, `tamanho` → `size`,
`teste` → `test`, `mutacao` → `mutation`, `arquitetura` → `architecture`,
`contrato` → `contract`, `migration` stays, `termos` → `terms`, `morto` →
`dead`, `segredo` → `secret`, `dependencia` → `dependency`. They change in the
`workflow-drift` list, in `gate.md`, in the scripts' output and arguments, in
their tests, in `workflow.json` (`fast`, `not_applicable`, `pending`) and in
every caller (CI workflows, pre-push hooks, `CLAUDE.md`). CI workflow file names
in TEAjudo (`scripts-portao.yml`, ...) are repo code and keep their names; only
their calls change.

### Labels and milestone

Renamed with `gh label edit` and the milestones API, so issues keep them:

| Old | New |
|---|---|
| `investigando` | `investigating` |
| `em-execucao` | `in-progress` |
| `conferencia` | `daily-check` |
| `00. Saúde técnica` | `00. Tech health` |

`ready-for-agent` stays. Only the labels the setup applies are in scope; other
TEAjudo labels (`bloqueada`, `revisar-dono`, `debito-tecnico`, ...) belong to the
repo and stay.

## Where it lands

- `~/.dotfiles` (`ai/`, plus the files outside `ai/` that name a renamed skill
  or command: `docs/machines.md`, `docs/media.md`, `terminal/bin/secrets`,
  `tests/machines.sh`, `.github/workflows/checks.yml`).
- TEAjudo: `TEAjudo/teajudo` (meta repo, `ficha.json` only), `TEAjudo/api` and
  `TEAjudo/frontend` (`ficha.json`, the gate interface, and every file that
  reads either: CI workflows, `CLAUDE.md`, pre-push hooks, gate tests), each as
  a PR to `dev`.
- GitHub: labels and the milestone in every repo the scripts manage.
- Both machines (fedora, arch): `dotter deploy` after merge so old symlinks go
  away and new ones appear.

## Calls made while writing (builder check)

- **Which repos have `ficha.json`:** only `TEAjudo/teajudo`, `TEAjudo/api` and
  `TEAjudo/frontend` (checked on fedora; `ai/docs/fluxo-repos.txt` lists the
  same three). No Unimed or personal repo has one.
- **Global rules:** the "hard rules" injected into every session are
  `ai/.omp/agent/RULES.md`, so they are covered. `ai/.claude/CLAUDE.md` and
  `ai/.omp/agent/AGENTS.md` are copies of `ai/AGENTS.md` and follow it.
- **Instruction or example, in Portuguese-output skills:** text the agent reads
  as an order is English. Text that shows the output itself (quoted phrases,
  before/after pairs, word lists of what to write or avoid writing) stays
  Portuguese. "Avoid jargon: write *usar*, not *utilizar*" becomes an English
  rule with the Portuguese words kept.
- **Label and milestone order:** labels and the milestone are renamed by a
  small `gh` loop right after the PRs merge, in the same sitting. In the gap the
  only effect is a missing label on a `board sync`, which the next sync fixes.
  The milestone is renamed only where it exists. Files that quote the old
  milestone title or labels are part of the text translation.
- **Runtime state:** anything outside the repos that calls a renamed command
  (systemd user timers, cron, herdr automations, omp config) is updated in the
  same cutover; herdr automations are empty today. Open issues keep their
  labels through the rename. Worktrees need nothing.
- **The `visivel` binary:** the extension spawns an external `visivel`
  command that is not on this PC's PATH outside a herdr session. The builder
  finds where it comes from: if it lives in a repo Raphael owns, it is renamed
  to `visible` with the tool; if not, the tool is renamed and keeps spawning the
  external command.

## Left to the builder

- Wording of every translation, as long as meaning and rules are kept.
- How to find every reference to a renamed name (a grep list is enough).
- Order of the merges, as long as no machine runs new scripts against an old
  `ficha.json` for longer than the merge window.
