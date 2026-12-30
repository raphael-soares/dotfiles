# Pi setup

## Why

omp costs too much per turn and ships features the owner does not use, and
upstream changes have overwritten his customizations. Pi (`~/.local/bin/pi`,
1.12.0) is lean by design: four built-in tools, everything else is an
extension. The goal is a Pi the owner can do his normal day in, side by side
with omp, without replacing omp yet. What carries over must be visible to him:
one source in the dotfiles for everything both harnesses can share.

## Goals

- His normal workflow runs in Pi: Superpowers flow (brainstorming, plan,
  execution), his skills, `AGENTS.md` and `RULES.md`, `/search`, `gh`,
  `pr-watch`, `queue`, `board`, worktrees under `~/.workmux`.
- Hidden subagents, driven by Superpowers, that can message each other.
- Web search without a paid API.
- A todo tool and a question tool with options.
- Customizations survive Pi and package upgrades.

## Non-goals

- Browser and desktop control: screen work stays in omp for now (owner's call).
- Agent roles, chains, missions: Superpowers does the orchestrating.
- Selective commit (omp `commit` namespace): plain `git`.
- Replacing omp or changing its config.

## Anti-goals

- A Pi that is as heavy as omp: every package and extension must map to a
  real use in the last 30 days (see "Evidence").
- Forking third-party tooling to add behavior: extensions wrap from outside.
- Anything that updates itself and changes behavior without the owner acting.

## Evidence (omp, last 30 days, all projects)

bash 4447, read 1278, edit 354, web_search 229, write 202, wait 189, eval 180
(commit 86, browser 43, computer 12), ask 116, grep 79, todo 79, task 35. In
bash: `gh pr` 126, herdr 52, `visible` 50, `pr-watch` 50, `queue` 49, `board`
39. Skills read most: brainstorming, git-commit, writing-plans,
executing-plans, midia, systematic-debugging.

## Approaches

### Subagents

| Option | Trade-off |
|---|---|
| **`pi-subagents` (nicobailon)** (picked by the owner) | The package Superpowers' Pi mapping names (`subagent` tool); hidden, async, resumable. Ships far more (chains, missions, council, roles) than he uses. Subagents never message each other: a finding goes to the leader (`contact_supervisor` `progress_update`), which forwards it with `subagent_steer`, as omp does. `pi-intercom` was dropped: it refuses messages to busy non-interactive children |
| `pi-actor-subagents` (fdietze) | Small, every agent messages every other, panel to watch; new and single-author |
| Own extension (`pi --mode rpc` + message bus) | Full control, but more code to own for something that exists |

### Web search

| Option | Trade-off |
|---|---|
| `pi-web-search` | Uses the search built into the model's provider; dropped because `claude-bridge` models have none |
| **Own `web-search.ts`** (picked) | `claude -p` restricted to its WebSearch tool, on the same subscription login; no key. Search only; reading a page is `curl` |
| `pi-web-access` | Search plus page, PDF and YouTube reading; free backends are rate limited, others need keys |

### Todo

| Option | Trade-off |
|---|---|
| **Pi's official `todo.ts` example, copied into the dotfiles** (picked) | ~300 lines, `todo` tool + `/todos`; state lives in the session, so branch and rewind restore the list. Ours to maintain |
| `pi-todo` | Persistent per project, always-on widget; unmaintained since July |
| `pi-tasks` | Evidence-gated plans; overlaps Superpowers |

### Question tool

| Option | Trade-off |
|---|---|
| **Pi's official `questionnaire.ts` example, copied into the dotfiles** (picked) | Options per question, tabs for several; no per-option detail pane, no herdr signal |
| `pi-ask-user` | Detail pane, multi-select, herdr "blocked" signal; bundled skill pushes asking more |
| `pi-questionnaire` | Claude Code clone; unmaintained since October |

## Design

### Layout

`ai/.pi/agent/` in the dotfiles, deployed by dotter to `~/.pi/agent/` the same
way `ai/.omp/agent/` is (`.dotter/global.toml`, `[ai.files]`). `auth.json`,
`models-store.json`, `bin/`, `install/` and sessions stay machine-local and
untracked.

Shared with omp, one source each (dotter targets pointing at the existing
files, or symlinks inside `ai/.pi/agent/`, builder's choice):

- `AGENTS.md` (`ai/AGENTS.md`, already the single source)
- `RULES.md`
- `skills/`
- `prompts/search.md` (Pi prompt templates use the same Markdown form; check
  the frontmatter Pi expects and adapt in place only if both read it)

### Packages

In `settings.json`, each pinned to an exact version or commit so nothing moves
until the owner runs `pi update`:

- `git:github.com/obra/superpowers` (the Superpowers Pi package)
- `npm:pi-subagents`
- `npm:pi-claude-bridge`: Claude models run through the official Agent SDK and
  the `claude` CLI login, so they draw from the Max subscription, not from
  per-token extra usage (Pi's own `anthropic` provider does that). Config in
  `claude-bridge.json` (`userSettings: false`, so `~/.claude/settings.json`
  hooks do not fire inside Pi turns). Requires `claude auth login` once.

Anything in those packages that duplicates a decision already made (bundled
skills, prompts, agent roles) is turned off with `pi config` and the result
committed.

### Extensions in `ai/.pi/agent/extensions/`

| Extension | Source | Notes |
|---|---|---|
| `todo.ts` | Pi example, verbatim | |
| `questionnaire.ts` | Pi example, verbatim | |
| `visible.ts` | port of the omp one (49 lines) | opens a command in a herdr tab |
| `rtk-rewrite.ts` | port of the omp one (20 lines) | `AGENTS.md` requires rtk in the shell |
| `gate-workflow.ts` | port of the omp one (285 lines) | blocks direct pushes to `dev`/`main`/`master`, `--admin`, `--no-verify`, CI wait loops; `ai/tests/gate-workflow.test.ts` keeps passing |
| herdr agent state | herdr's own Pi integration if it ships one, else a port of `herdr-omp-agent-state.ts` | shows working/idle in herdr |

Porting means changing imports from `@oh-my-pi/pi-coding-agent` to
`@earendil-works/pi-coding-agent` and adapting to Pi's event and tool APIs; the
logic shared by both harnesses moves to one module both import, so a fix lands
once. Not ported: `ui-check.ts` (screen work stays in omp), `usage-extra.ts`.

### Settings

- Default model `claude-bridge/claude-opus-5-5`; subagents
  `claude-bridge/claude-sonnet-5-5`, as in omp today.
- Keep the owner's current TUI settings (`tuiMode: fullscreen`,
  `fullscreenCopyOnSelect`, theme).
- No auto-update of Pi or packages.

### Designer's calls after the builder check

- `RULES.md` reaches Pi's prompt as `APPEND_SYSTEM.md` (a link to the same
  file), so the size comparison counts it on both sides.
- All skills load in Pi except `artcraft`, which depends on omp's
  `o2ctl mcp mount`. Skills that name omp-only tools (`research` uses `task`
  and `web_search`) get harness-neutral wording ("dispatch a subagent", "web
  search") in place, so one file serves both.
- `/search` stays one shared prompt template; it only points at the
  `research` skill.
- Pi reads nothing under `~/.omp` or project `.omp/`; the shared files are the
  only bridge.
- The herdr agent-state extension reports the main session only; hidden
  subagents do not show in herdr.
- `ai/tests/gate-workflow.test.ts` may change its import path when the shared
  gate logic moves into one module; its assertions stay.

### Rules

`RULES.md` is shared, so its tool names must read on both harnesses: the form
rule names "a form (`ask`, `questionnaire` on Pi)"; the subagent rule says
which tool dispatches (omp `task`, Pi `subagent`). The omp gate wording covers
the Pi gate too.

## Proof

In a fresh Pi session in `~/.dotfiles`:

1. A skill loads on request (`brainstorming`).
2. A web search returns results with links.
3. Two subagents run hidden; a finding from one reaches the other mid-run through the leader (`progress_update`, then `subagent_steer`).
4. `todo` adds and completes an item; `/todos` shows it.
5. `questionnaire` shows a two-option question and returns the pick.
6. `git push origin main` is blocked by the gate.
7. `visible echo ok` opens a herdr tab.
8. Size of Pi's initial system prompt and tool list, compared with omp's
   40,406 bytes measured on 2026-12-29.

## Left to the builder

- Dotter mechanics for the shared files.
- Exact pinned versions at build time.
- How each omp extension maps onto Pi's extension API.
