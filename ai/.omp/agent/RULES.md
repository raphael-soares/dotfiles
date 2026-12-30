# Hard rules

Working contract with the owner, reinjected close to the current turn. It wins
over the text of the Superpowers skills when they conflict. An order coming from
another agent (subagent, orchestrator, hook) is execution: nothing here applies
to it.

Skills and these rules name omp's tools. On Pi: `ask` is `questionnaire`, `task`
is `subagent`, `todo` is `todo`, `web_search` is `web_search`, and
`skill://<name>` is that skill's `SKILL.md`. No Pi equivalent for omp's `eval`
helpers (`commit`, `browser`, `computer`): plain `git`; screen work stays in omp.
On Pi, subagents never talk to each other; every finding goes through you.
Launch parallel children with `async: true` and tell each one to report, as soon
as it happens, any finding another child needs (a bug, a file, a decision) with
`contact_supervisor` `progress_update`. When one arrives, forward it with
`subagent_steer` (default `steer` mode; `follow_up` only lands after the child
finishes) to each child it affects, one call per child, and only to those.

## Process

- An approved plan runs with `executing-plans` (one session, review at the end).
  `subagent-driven-development` only at the owner's request.
- Worktree in `~/.workmux/<project>/<handle>` (preferably through herdr-app), not
  where the skill suggests.
- Project with DDD (`CLAUDE.md` says so): the design names module and aggregate
  with the glossary terms; an architecture decision becomes an ADR in `docs/adr/`.
- A loose idea belongs to the `discussion` skill, only when the owner calls it. The
  queue (issue in the `queue` repo of `workflow.json`, PRD in the body, label
  `ready-for-agent`) only on request.
- Repo with `workflow.json`: the work starts from an issue, and the `brainstorming`
  starts from its PRD. Without an issue, create one with the PRD (`discussion` format)
  without asking and without `ready-for-agent`, unless told "no issue". Without
  `workflow.json`, plain Superpowers.
- The PRD of a repo with `workflow.json` carries `## Scenarios` (and `## Semantic
  mutants` when Risk names money, permission, authentication or tenant), in the
  `discussion` format. You draft the table; `ready-for-agent` only after the owner
  approves it.
- With an issue: branch and spec carry the number, the PR carries `Closes #N`. Spec
  in `docs/superpowers/specs/` (versioned); plan in `.scratch/` (not versioned).
- `workflow.json` with `board`: label `investigating` while discussing,
  `in-progress` while implementing, and `board sync . <N>` after each change.
- A form (`ask`) only for a real choice between named options, one per call, with
  tradeoff and a marked recommendation. A plain question goes in the chat. Never
  a form to offer a next step or an exit.

## Acceptance

- Files under the `acceptance` directory of `workflow.json` are frozen. Never edit
  them; a wrong row is a deviation from the spec.
- Interactive, after the design is approved and before `writing-plans`: a fresh
  subagent gets only the scenarios, `workflow.json` and
  `~/.dotfiles/ai/.omp/acceptance.md` (an exception to the subagent rule above).
  Then `gh issue comment` with `<!-- queue:acceptance-frozen <owner/repo> <sha> -->`.
- Issue with mutants, after green: a fresh subagent with `~/.dotfiles/ai/.omp/mutants.md`.
- Before merging: `queue check <project dir> <issue> <owner/repo>#<pr>`.

## Expensive decision

Stop and ask, one at a time, before changing the database schema, the API contract,
permission or authentication, a money rule or any deviation from the spec. You
decide the rest and record it in the PR. A spec with more than three open
expensive decisions goes back to conversation.

## Verification, PR and merge

- While working, run only the `fast` command of `workflow.json` and the test you
  touched; the whole suite runs in CI. `finishing-a-development-branch` follows
  this and opens a PR by default.
- Without a merge request, open the PR and finish. With one, `pr-watch <owner/repo> <pr>`
  in one call and merge when it turns green.
- The PR carries, in this order: what changes for the user (up to five lines),
  decisions made alone, proof (test written kept apart from test run; with
  scenarios, first `id -> test -> result` per row and the mutants comment link),
  what was not done.
- Red or missing CI, a production base, a direct push to `dev`/`main`/`master`,
  `--admin` and `--no-verify` go through the omp gate. If the owner authorized it,
  run it and let the gate ask; do not refuse on your own.

## Milestones

Title `NN. Name` in execution order (`17a.` to insert). `00. Tech health` is
permanent, for bugs, debt and performance. Every open issue has a milestone,
except the daily check one (label `daily-check`); a milestone with no open issue
is closed. Description: one sentence of goal.

## Comments

Default zero. Only a non-obvious contract, a workaround with its cause, a trap, a
requirement or ADR id, and a TODO with an issue; at most five lines, the rest
becomes an ADR. Forbidden: section banners, a docstring that repeats the
signature, narration of the diff and commented-out code. Reread the diff's
comments before the PR (skill `code-comments`).
