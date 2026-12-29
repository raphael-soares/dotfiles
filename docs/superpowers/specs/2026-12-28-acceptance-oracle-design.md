# Acceptance oracle

Depends on `2026-12-28-english-setup-design.md` (branch `feat/english-setup`),
which merges first. Every name here is the post-migration name: `workflow.json`,
`queue`, `board`, `workflow-drift`, `scripts/gate --blocks --only`,
`gate-workflow.ts`, `no-human.md`, the `discussion` skill, `docs/gate.md`.

## Intent

Today the session that implements an issue also decides what "done" means,
writes the tests that prove it and writes the Proof section of the PR. Nothing
ties an acceptance line of the PRD to a test. In TEAjudo#797 the Aceite named
four refusal paths; the PR's "tests written" covered two of them, and finding
whether the other two had tests took a clone and a grep. The gate already
proves tests can fail (mutation on written lines, 80%); it cannot prove they
test the right behaviour, because the same agent wrote both.

Raphael wants an oracle of behaviour that the implementing agent does not
write and cannot quietly change, across every repo with `workflow.json`.

## Goals

- Every issue that changes observable behaviour carries a scenario table,
  approved by Raphael before it is ready for an agent.
- The tests for that table are written by a session that saw only the table
  and the module's public API, never the implementation plan, and are frozen.
- The gate fails when a scenario has no test or its test is red.
- A PR that changes a frozen scenario file or its tests is never merged without
  Raphael, by `queue` or by an agent.
- Issues whose Risk section names money, permission, authentication or tenant
  isolation also carry 1 to 3 semantic mutants, and the PR shows each killed.

## Non-goals

- Implementing the `acceptance` block inside each repo's `scripts/gate`. Each
  repo gets an issue; this design defines the contract.
- The wider ratchet against weakening gates (`@Disabled`, removed assertions,
  edits to architecture tests). Separate recommendation, separate design.
- Frontend scenarios at end-to-end level. Repos test at their cheapest
  black-box layer (below).
- Retrofitting tables onto closed issues.

## Anti-goals

- Ceremony on issues with no behaviour (renames of copy, refactors, test
  migrations): they declare it and skip the table.
- A table written and approved by agents alone. Approval is Raphael's.
- Gherkin/Cucumber step glue: another agent-written layer where interpretation
  hides.
- Acceptance tests that blow TEAjudo's Spring test budget
  (`OrcamentoDeTestesComSpring`).

## Decisions taken with Raphael

| Decision | Reason |
|---|---|
| Acceptance tests enter through the module's public API with in-memory adapters; HTTP only when the behaviour is the contract itself (status, message, partial PATCH) | fits the Spring test budget and stays black-box to the implementation |
| An agent drafts the table, Raphael approves it before `ready-for-agent` | he reviews data, not code; no approved table, no queue |
| Changing a frozen test puts the PR on owner review; `queue` does not merge | a legitimate change does not deadlock the work |
| Semantic mutants only when Risk names money, permission, authentication or tenant; 1 to 3 per issue | cost goes where a mistake hurts |
| A separate `mutants` session applies each mutant and reports on the issue; `queue` trusts that report, not the PR body | the executor stays out of its own proof |
| Global: every repo with `workflow.json` | Raphael's call |
| Required for every issue with observable behaviour change; no-behaviour issues declare it; a bug's table is one row, the reproduction | the oracle sits where it has value, and the declaration is visible in the issue he approves |

## Approaches

1. **Table only in the issue; the gate fetches it from GitHub.** One source.
   Rejected: the gate would need network and a cross-repo token (TEAjudo keeps
   issues in `teajudo`, code in `api`), breaking "same gate in hook and CI".
2. **Table copied to a versioned file next to the tests; gate stays local;
   `queue` checks the copy against the approved issue before merging.**
   Chosen by Raphael.
3. **Traceability only (ids in tests, owner review on test diffs).** Rejected:
   the implementing agent still writes the acceptance tests, so independence,
   the point of the change, is lost.

## Design

### The table in the PRD

The PRD template (owned by the `discussion` skill) gains two sections after
the acceptance section. Their headings are fixed English markers, like the
existing `Repos:` line, because `queue` parses them; the body follows the
repo's language.

```markdown
## Scenarios
| id | given | when | then |
|---|---|---|---|
| A2.1 | operator lock on; item has 2 authorized, 2 scheduled | clinic schedules a single session | refused with the balance message; no session created |

## Semantic mutants
- M1: the lock counts only the current clinic's sessions instead of all clinics
```

- Ids are `A<acceptance line>.<k>`; scoped by issue, so tests name them
  `<issue>-A2.1` (the issue number of the queue repo).
- Multi-repo issues add a `repo` column; each repo receives only its rows.
- A bug's table is one row: the reproduction.
- No behaviour change: the section holds one line,
  `No behaviour change: <reason>`, and no table.
- `## Semantic mutants` appears only when Risk names money, permission,
  authentication or tenant. Each mutant is one sentence describing a wrong
  behaviour, not a code patch.

**Approval.** `ready-for-agent` is the approval of the table. No new label.
`queue` refuses an issue without a `## Scenarios` section (owner gets it back
with the reason), and a section with a table but no rows.

### Who drafts the table

- In conversation (`discussion` closing "register for later", or
  `brainstorming` on a repo with `workflow.json`): the agent drafts the table
  from the acceptance lines, shows it, Raphael corrects and approves; only then
  is `ready-for-agent` applied. `discussion` today applies the label on
  registering; that changes to "after the table is approved in the
  conversation".
- Issues created without Raphael (the RULES "no issue, create one" path) never
  get `ready-for-agent`, as today.

### The acceptance session

A fresh session whose input is the issue's `## Scenarios` table, the repo's
`workflow.json` and the public API of the touched modules. It does not read
plans, specs beyond the PRD, or implementation code outside public APIs.

It writes, in each repo, under the directory `workflow.json` names in the new
key `acceptance` (a directory inside the repo's test tree, e.g.
`src/test/java/<base package>/acceptance/`):

- `<issue>.md`: the rows of the approved table for that repo, verbatim.
- The tests for those rows, in files whose name carries the issue number
  (e.g. `Acceptance797Test.java`), one test per row, the id in the test's
  name. They exercise the cheapest layer that is black-box to the
  implementation (in TEAjudo api: the module's public API with the existing
  in-memory adapters; HTTP only for contract behaviour). Everything an issue
  freezes lives under that directory, so "frozen" is a path check.

Tests start red, except rows that describe today's behaviour (characterization,
green from the start). It commits once per repo, with the trailer
`Acceptance-frozen: <queue repo>#<issue>`, and pushes.

If a row cannot be tested as written, the session asks on the issue with the
`queue` question marker and stops; nothing is frozen.

**Where it runs.**

- `queue`: a new session type `acceptance` before `execution`, model `@task`,
  its own turn ceiling. Like execution, one session covers every repo of the
  issue, using the same `queue/<n>` worktrees and branches. After it, `queue`
  checks each repo got its trailer commit, then posts one issue comment per
  repo with the marker `<!-- queue:acceptance-frozen <repo> <sha> -->` and
  records the comment id in its own state. Execution starts only when every
  repo has a marker.
- Interactive (Raphael present): after the design is approved and before
  `writing-plans`, the main agent dispatches the acceptance session as a fresh
  subagent with only those inputs, then posts the same marker comments. This
  is an explicit exception to "subagent-driven-development only on request" in
  RULES.

### The `acceptance` gate block

New fixed block name `acceptance` in `docs/gate.md` and `workflow-drift`'s
list. Purely local, same in hook and CI:

1. Every row id of every `<issue>.md` under the `acceptance` directory has at
   least one test under that directory carrying `<issue>-<id>`.
2. Those tests pass.
3. Violations follow the gate contract: file, rule, what to do.

The block does not judge whether a frozen file changed; that needs the issue,
so it lives in `queue` and the hook. Repos that cannot implement the block yet
declare it in `pending` with an issue, as today.

### Freeze check and owner review

A new setup-applied label `owner-review` (English, applied by the setup; not
TEAjudo's own `revisar-dono`, which the English migration leaves as repo
label).

Before merging a PR, `queue`:

1. Takes the baseline sha per repo from the latest marker comment `queue`
   recorded in its state (interactive path: the latest marker on the issue).
   No marker for a repo the PR touches: owner, with the reason.
2. If `git diff <sha>..HEAD` touches the `acceptance` directory, or the PR
   diff touches any path of another issue there (`<other>.md` or a test file
   carrying another issue number), adds `owner-review` and assigns Raphael.
3. Compares `<issue>.md` with the rows of the issue's current `## Scenarios`
   table for that repo (whitespace-normalized). Mismatch: owner.
4. If the issue has semantic mutants, requires the mutant session's result
   comment (below) with every mutant killed. Missing or survived: owner.
5. Never merges a PR labelled `owner-review`. Only Raphael removes it.

`gate-workflow.ts` blocks `gh pr merge` on a PR labelled `owner-review` (the
main agent with UI may ask Raphael to release it, as with the other merge
rules). The existing test that asserts a merge passes with a `revisar-dono`
label changes to assert the block with `owner-review`; `revisar-dono` stays a
TEAjudo label with no setup meaning.

A change to frozen tests is legitimate when a row was wrong; the path is the
"deviation from spec" rule: ask on the issue, Raphael fixes the table and puts
`ready-for-agent` back, and `queue` runs the acceptance session again. Its new
marker replaces the old one in `queue`'s state.

**Trust model.** Agents and `queue` share Raphael's GitHub identity, so comment
authorship proves nothing. The marker `queue` trusts is the one it recorded
itself right after its own acceptance session. This guards against drift and
shortcuts, not against an agent forging `queue`'s local state; that residual
risk is accepted.

**Issues already in the queue.** No grandfathering: a `ready-for-agent` issue
without `## Scenarios` goes back to Raphael with the reason, like any issue
missing its table.

### Semantic mutants

Mutants are verified by a separate session, not by the executor. After the
execution session's PR is green on the gate, `queue` (or, interactively, the
main agent through a fresh subagent) runs a `mutants` session whose input is
the issue's `## Semantic mutants`, the branch and the repo's test commands.
For each mutant it applies the described wrong behaviour as a temporary
change, runs the acceptance tests and the touched module's tests, records
killed or survived, and reverts. It changes no code and commits nothing. It
posts one issue comment with the marker
`<!-- queue:mutants <repo> <sha> -->` and a line per mutant id with its
result, for the PR head `sha` it tested.

A survivor sends the issue back to execution (a fix round) to add a test that
kills it, outside the frozen directory; then the mutants session runs again on
the new head. Survivors after the fix-round limit go to Raphael. `queue`
trusts only a result comment for the current PR head.

### Proof section

The PR's Proof gains, first, the map `id -> test -> result` for every row, and
a link to the mutants result comment when any. The rest of the PR format is
unchanged.

### Measuring

`queue` already logs fix rounds and owner escalations. It also logs, per
issue: rows, rows red at freeze, `owner-review` triggers and reasons, mutants
survived on first run. After ten queue issues, Raphael and an agent read the
log to decide what to keep (a builder call on the log format).

## Where it lands

- `~/.dotfiles/ai`: RULES (process and PR sections), `no-human.md`, the
  `discussion` skill (PRD template and closing), `queue` (session types `acceptance` and `mutants`,
  issue checks, freeze check, merge rules, log), `gate-workflow.ts` and its
  test, `docs/gate.md` (block `acceptance`, key `acceptance`),
  `workflow-drift` (block list, key type), tests of `queue`.
- The `owner-review` label created by `queue`/`board` setup where they create
  the other labels.
- Each repo with `workflow.json` (TEAjudo api, frontend, meta): `acceptance` in
  `pending` with an issue in the queue repo, one issue per code repo to
  implement the block. TEAjudo api first.

## Left to the builder

- Prompt wording of the acceptance session and the mutant step.
- How `queue` parses the table and normalizes it.
- Turn and time ceilings of the acceptance session.
- How each repo's gate finds ids in tests (grep of the test sources is enough).
- Log format and location.
