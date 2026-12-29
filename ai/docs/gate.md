# Gate: contract

1. One entry point per repository: `scripts/gate`. The hook and CI call that entry. No check runs only in CI.
2. Exit 0 clean, 1 violation, 2 tool error. A tool error never becomes clean.
3. No variable turns off a block or a rule.
4. A new file is checked in full; an old file, on the lines the PR wrote.
5. An exception is a line in a versioned file (`scripts/gate-exceptions.tsv`), with who decided and the reason. It shows in the diff.
6. Blocks have fixed names: format, static, size, test, mutation, architecture, contract, migration, terms, dead, secret, dependency, measurement, acceptance. A block that does not apply goes in `not_applicable` in `workflow.json`, with the reason; a block that is missing goes in `pending`, with the issue.
7. Each violation names the file, the rule and what to do.
8. Block `acceptance` fails when a row id of any `<issue>.md` in the `acceptance` directory has no test under that directory whose name carries `<issue>-<id>`, or when such a test is red. It reads only the repository: no network, same in hook and CI.

Flags: `--blocks`, `--only <block>`, `--all`, `--part`.

`workflow.json` at the root: `queue`, `integration`, `production` (empty when the integration branch is already production), `gate`, `fast`, `proof`, `not_applicable`, `pending`, `extras`, `skill_prefix`, and `acceptance` once the block exists: the directory inside the test tree that holds each issue's frozen `<issue>.md` and its tests (files named with the issue number). A repository that only holds the queue declares `queue`, `repos` and `skill_prefix`.

A repository without a gate that only wants the queue or the board (personal project) declares `queue` and `integration`; `workflow-drift` does not require the gate fields from it. Any `workflow.json` with `queue` accepts `board`: the URL of the repo's GitHub Project, which `board create` writes and `board sync` updates from the state of the issues.
