# Compact tool rows in Pi

## Intent

The owner watches the agent while it works, to catch it heading the wrong way
early. They read messages, commands, diffs and sometimes thinking together. What
gets in the way is volume: each command and each exploration step takes several
lines (a boxed header plus a 5 to 10 line output preview, even with `Ctrl+O`
collapsed), so the messages and diffs that matter get lost between them.

## Goals

- A `bash` call reads as one line: the command, success or failure with exit
  code, duration.
- `read`, `grep`, `find` and `ls` read as one short dim line: verb and target.
- Output stays one click (or `Ctrl+O`) away, in Pi's original rendering.
- Each kind has its own look: agent text in an orange box, commands and
  exploration on a gray one-line strip, diffs with their own colors.

## Non-goals

- No tabs, panes or sidebar. The owner dropped that direction: colors per kind
  plus Pi's existing toggles (`Ctrl+T`, `Ctrl+O`, vimify folds) are the plan.
- No change to `edit` and `write` (full diff, including new files and large
  rewrites), messages, thinking (`Ctrl+T` stays) or any other tool.

## Anti-goals

- Hiding what the agent did. Every action keeps its own visible line.
- Depending on Pi internals that can break silently on update. One exception,
  chosen by the owner: the agent text box (see Design), which degrades to stock
  Pi rendering instead of breaking.

## Approaches

1. One line per action using only the public renderer API. Exploration is not
   grouped; each action keeps Pi's fixed blank line above it, so a block goes
   from about 7 lines to 2. Chosen: survives Pi updates.
2. Real grouping of consecutive exploration into one line by patching Pi's tool
   row internals to drop the per-row spacer. Rejected: fragile, the same failure
   mode as pi-vimify's `buildVisualLineMap` break on Pi 1.11.
3. Approach 1 plus an upstream request for an official grouping option. Not
   chosen now; the next step if ungrouped exploration bothers the owner.

## Design

- File: `ai/.pi/agent/extensions/compact-tools.ts`, registered through
  `pi.registerToolRenderer`, only for `bash`, `read`, `grep`, `find`, `ls`.
- Collapsed: `renderShell: "self"`, a single line on a gray strip
  (`toolPendingBg`).
  - bash: `$ <first line of command>` with `…` when the command has more lines
    or does not fit; right side `⋯ <elapsed>` while running, `✓ <duration>` on
    success, `✗ exit <code> · <duration>` on failure.
  - read/grep/find/ls: dim verb and target (path, pattern and path); a failed
    call shows in the error color on the same line.
- Expanded (row click or `Ctrl+O`): delegate to the renderers returned by
  `next()`, so Pi's original rendering with full output shows.

- Agent text box: `ai/.pi/agent/extensions/agent-highlight.ts` wraps
  `AssistantMessageComponent.updateContent` and gives each text Markdown slot an
  orange background (`searchMatchBg`) with one row of vertical padding.
  Thinking blocks are untouched. Pi offers no public hook for this (only
  `registerMarkdownTransformer`, which changes text, not background); the owner
  chose the internal patch over a colored label line or a blockquote bar. If
  `updateContent` or `markdownSlots` disappear, the patch does nothing.

## Left to the builder

- Exact verb labels and how `grep`/`find` arguments are abbreviated.
- How the exit code is read from the bash result.
- How to switch between the self shell (collapsed) and Pi's boxed shell
  (expanded), given `renderShell` is chosen per tool, not per render.
