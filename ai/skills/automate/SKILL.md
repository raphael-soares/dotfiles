---
name: automate
description: Use when the user invokes /automate or asks to schedule a recurring agent task (herdr-automations); interviews the user and creates the automation via the CLI.
---

# /automate

Creates a scheduled herdr-automations job from the conversation. It shows up in
the Schedule panel of herdr-app (robot button or `ctrl-space a`) and runs in an
hc terminal with the omp of the chosen account.

## 1. Check the CLI

Run `herdr-automations list --json`. If the command fails or the `backend` field
is not `hc`, tell the user to install herdr-setup (the installer lives in
`~/Code/Personal/herdr-setup`; `~/.dotfiles/.dotter/missing.sh terminal` shows
the clone, if missing) and stop here.

## 2. Collect what is missing in one question

Fill in what the conversation already answers. "This repo" is the current git
root (`git rev-parse --show-toplevel`). The rest goes in a single `ask` call,
with:

- What the agent should do (textarea), prefilled if the user said it.
- When (radio): Once, Hourly, Daily, Weekdays, Weekly, Custom cron. With it, the
  time (`HH:MM`; for Hourly, only the minute), weekday checkboxes for Weekly, a
  text field for the Custom cron and a date field (`YYYY-MM-DD`) for Once. A
  one-off request ("tonight at 3am", "tomorrow at 9am", "Friday at 6pm") already
  selects Once and fills date and time.
- Repository (radio): the current repo, the local folders of the spaces
  (`herdr-app ls`) and the repos at `~/Code/<Area>/[<system>/]<repo>` (up to
  three levels, `docs/home.md`) that have `.git`
  (`find "$HOME/Code" -maxdepth 4 -name .git | sed 's|/\.git$||'`).
- Account (radio): Personal (`omp-personal`) or Work (`omp-work`). Pick Work
  when the repo is under `~/Code/Unimed`, Personal otherwise.
- Where it runs (radio): New worktree (default) or Repo root.

## 3. Rewrite the request as a self-contained prompt

The scheduled agent does not see this conversation. The prompt must state the
goal, the scope (files, PRs, issues), where the result goes (PR comment, written
file, opened PR) and when to stop. No "as we agreed" or reference to anything
that only exists here.

## 4. Build the cron and the name

Same rules as the Schedule editor:

| When | Cron |
|---|---|
| Hourly at minute M | `M * * * *` |
| Daily at H:M | `M H * * *` |
| Weekdays at H:M | `M H * * 1-5` |
| Weekly at H:M on days d1, d2 (0 = Sunday) | `M H * * d1,d2` in order |
| Custom | the cron as the user wrote it |
| Once on D at H:M | no cron: `"at": "D" + "T" + "HH:MM"`, e.g. `2026-11-18T03:00` |

Relative dates come from `date`: "tonight at 3am" and "tomorrow" are the next
calendar day if the hour has already passed or it is after midnight; "this
evening" is today. A Once entry runs once and leaves the list afterwards (ran, failed or
missed). The laptop must be awake: if it is suspended at that time, the run is
marked missed and does not run late. Tell the user this. The workspace closes
itself when it finishes well.

Hour and minute without a leading zero (`30 9 * * 1-5`). The name is a short
kebab-case slug, without accents.

## 5. Show, confirm, create

Build the JSON with exactly these keys:

```json
{"name": "", "cron": "", "at": "", "repo": "/absolute/path", "workspace": "worktree",
 "workspace_id": "", "agent": "", "template": "omp-personal", "model": "",
 "prompt": "", "mcp_config": "", "timeout_minutes": 60}
```

Validate with `printf %s "$json" | herdr-automations put --dry-run`. If it
returns `problem`, fix and validate again. With a clean dry run, show the user
the name, the schedule in words, the next runs from the `next` field (Once has
only one), repo, account and the final prompt. Then one `ask` call with Create
and Adjust.

- Create: `printf %s "$json" | herdr-automations put`, then
  `herdr-automations list` to prove the entry is there.
- Adjust: ask what changes, redo step 4 and come back here.

Only run `herdr-automations run <name> --bg` if the user asks to test it now.
