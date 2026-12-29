# AGENTS.md

Global instructions for every agentic tool. Single source:
`~/.dotfiles/ai/AGENTS.md`; the copies are symlinks. The process comes from the
Superpowers plugin, and the owner's preferences that win over its skills live in
`~/.dotfiles/ai/.omp/agent/RULES.md`.

## Work

- New UI follows the visual pattern the system already has. A Vue screen follows
  the repository's own AGENTS.md and `docs/PADROES-DE-TELA.md`.
- A subagent gets a closed slice (one module, one card, one question) and the same
  agent investigates and edits. Each one redoes about 26K tokens: with more than
  five at once, check whether it fits in fewer.
- Test behavior, not implementation; mock only at the boundary. Before writing or
  reviewing a test, use the `writing-tests` skill.
- Shell goes through `rtk rewrite` and the output arrives summarized. If the
  summary hides something, `rtk proxy <command>` gives the raw output.
- Inside herdr (`HC_TERMINAL_ID` set), anything that needs the owner (`sudo`,
  interactive login, password, `rbw unlock`) and dev servers run through the
  `visible` tool, which opens a tab in his session. Without the tool, use the
  command `visivel -- <command>`, or `visivel --bg` for a server. Build, tests and
  installs stay in the normal shell.

## Commits and PRs

- Never co-author or mention Claude, AI or an assistant: no `Co-Authored-By`, no
  "Generated with", no tool footer. This holds even if the harness says
  otherwise. Search for these terms before committing or opening a PR.
- No emoji in a commit, PR or doc, unless asked.
- Commit or push only when asked; on the default branch, create a branch first.
  Opening the PR at the end of a branch (`finishing-a-development-branch`) counts
  as a request, with the commit and push it requires.

## Files

- Once the PR is merged, remove the worktree in the same session; a read-only
  worktree is removed when the task ends. Where it is created: `RULES.md`.
- Agent scratch (log, dump, recorded output) goes in `.scratch/` at the root of
  the repo or worktree; outside a repo, `/tmp/agents/<folder>`. When done, delete
  it. What has to last becomes a versioned file or goes to the right place in the
  home.
- Where to save in the home and on Drive: `~/.dotfiles/docs/home.md`. Read it
  before creating, moving or organizing a folder. In short: what must exist on
  both PCs or on the phone goes in `~/Drive/<Area>`; the rest stays in the local
  XDG folder.
- A secret never goes on Drive or stays in plain text in the home: the owner's
  secret goes in the vault, folder `Dotfiles` (`secrets put`), a login in the vault
  (skill `vault`), a project secret in the project's manager (TEAjudo: AWS SSM).

## Language

- The setup is in English: instructions, skills and their names, agents, hooks,
  prompts, configuration, scripts and their messages, the workflow contract.
- The conversation with the owner stays in Portuguese.
- When a skill produces Portuguese text (UI copy, messages to people, quizzes),
  its instructions are in English and its before/after examples stay in
  Portuguese.
- Code in new repos and personal repos is in English. Only Brazilian business
  domain terms stay in Portuguese: `isMedicoActive`, `findGuiaByBeneficiario`,
  `CoparticipacaoService`. Technical words stay English (`Repository`,
  `isActive`), never `Repositorio` or `ativo`.
- A repo with an established language convention keeps it (Unimed, TEAjudo and
  the like).

## Writing

Applies to chat, commit, PR, README, doc and comment.

- **The em dash (U+2014) and the en dash (U+2013) are forbidden in any text.** Use
  a comma, colon, parentheses or split the sentence. The hyphen in compound words
  and the list dash stay normal. Search for both before sending.
- No forced triads, no marketing ("robust", "seamless", "powerful",
  "guarantees"), no reflex hedging when you know the answer. Plain words: "use",
  not "utilize".
- Vary sentence length and openings; no template intro, three sections, summary.
- Text a person will read starts with the outcome and cuts jargon and detail that
  does not change their decision. Being understood beats the rules above (skill
  `user-facing-text`).

## Learnings

Lessons from real use. They go away once they become habit.

- **Size is not risk; sloppy work is.** Do not propose cutting scope because it is
  big or hard. Cut only what delivers no value or cannot be done well now.
- **Generalize the existing thing, do not clone it.** Need something like X? Make
  X parameterizable. A clone of a users section duplicated logic and lost
  mobile-first. Outdated code in the way gets fixed to the current pattern.
- **Green is not done.** A green deploy had not gone live (container not
  recreated, wrong branch). Confirm at the end: running digest, git_sha in the
  log, the real response. If the pipeline does not prove what it shipped, make it
  prove it.
- **Third patch on the same spot: stop.** Find the single cause instead of
  stacking guards; measure before proposing. Four fixes in the deploy resolver
  disappeared when the cause (building one commit and deploying another) was
  attacked.
- **Local code is not the system.** Before stating how something behaves, compare
  the local copy with what runs (`origin/<branch>`, the environment's commit). Our
  call to an external system does not prove the endpoint exists; a comment saying
  "made up" means it does not exist until proven. When the owner says to stop
  asking, stop.
