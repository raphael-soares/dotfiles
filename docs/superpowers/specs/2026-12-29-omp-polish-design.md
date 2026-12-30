# omp polish

## Why

The owner finds omp expensive and full of features he does not use. Before
trying a minimal Pi setup in parallel, the current omp setup loses what costs
tokens on every turn without giving anything back. Decided in conversation,
one question at a time.

## Goals

- No model call the owner did not ask for: next-message prediction and the idle
  recap are off.
- Tools with zero use in 30 days are off: `debug`, `ast_edit`, `github`, `lsp`.
- MCP servers stay registered but inactive (`enabled: false`): the four
  ArtCraft apps and Vuetify. The agent activates one when needed with
  `o2ctl mcp mount <name>`.
- Questions: a form only for a real choice between named options; a plain
  question goes in the chat; never a form to offer the next step.

## Non-goals

- Updates stay automatic (`update.auto: true`), the owner's call.
- `computer`, `browser`, `eval`, `ask` and subagents stay.
- The default model stays Opus 5.5; revisit after measuring.
- The Pi setup is a separate design.

## Approaches for the MCP servers

| Approach | Trade-off |
|---|---|
| Per-project `mcp.json` | Fits Vuetify, but ArtCraft work lives in `~/Drive/Documents`, not in a repo, so there is no project file to put it in |
| Remove from config, mount by full command when needed | Nothing to forget, but the agent must know the command line of each server |
| **Keep in config with `enabled: false`, mount by name** (picked) | One place to define each server, zero weight until used, `o2ctl mcp mount <name>` activates a configured but inactive server |

## Measure

`omp render-system` in `~/.dotfiles` before the change: 51,783 bytes, 572
lines. The same command after the change is the proof, plus `o2ctl mcp mount
vectorcraft` connecting in a fresh session.
