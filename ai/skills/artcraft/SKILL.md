---
name: artcraft
description: >
  Use for any work with an ArtCraft app on the fedora PC (VectorCraft,
  PhotoCraft, WordCraft, GridCraft or any other installed Craft): logo, vector,
  icon, photo, document, spreadsheet, PDF, video, audio; when the owner asks to
  open the window or see the work in the app, wants to install a new app, or an
  app server errors.
---

# ArtCraft apps

Each installed app becomes an MCP server in omp named after the app
(`vectorcraft`, `wordcraft`, ...), served by `craft-mcp <app>` from the dotfiles
`creative` module. This skill covers all of them: what differs between apps
comes from the server itself, not from here. How it works inside:
`docs/creative.md`.

## Starting in any app

1. Pick the app by the job and by the native format. The servers are registered
   but inactive, so they cost nothing until used: activate the app with
   `o2ctl mcp mount <app>` (in bash) before anything else. If the mount says the
   server does not exist, the app is not installed or registered (see "New app").
2. Read the instructions the server sends on `initialize` and list the commands
   (`command_list`, `list_commands` or `commands`, depending on the app) before
   calling anything. The apps are in alpha and rename commands between versions:
   never use a command name from memory.
3. Work without a window, in `~/Drive/Documents/<Area>/<project>/` (it is
   `~/Documents`; always pass the real path, `~/Drive/Documents`, because the
   app sandbox only sees that one), and save in the app's native format.
   Export (SVG, PNG, PDF, DOCX...) only when the owner asks, next to the native
   file.
4. Before saying done, render (`render_preview`, `render_page`, `render_frame`,
   `screenshot`; whatever the app has), look at the image and fix what is wrong.

## Window

- **No window by default.** `open_window` only when the owner asks ("open the
  window", "I want to see it", "show me in the app"). Offering at the end is ok.
- **Before `open_window`:** save and pass the path. What was not saved in the
  windowless engine does not reach the window.
- **With the window open** the owner also edits. Read the current state
  (`doc_inspect`, `inspect_document` or the equivalent) before each change and
  work on the open document, never on a copy. One owner request becomes one
  batch (`command_batch`, `batch`) with a readable label, so one Ctrl+Z undoes
  the whole request. Do not call `open_window` again.
- **Closing is the owner's job.** Ask them to close it (and save, if they want).
  Never `pkill`, the Quit menu or a shortcut.
- **Window closed:** the next call fails once with "window was closed ... Open
  <path> to continue". Open that file again before going on.
- An app with no port in `creative/apps` has no `open_window`: save and tell the
  path, the owner opens it by hand, with no shared history.

## Errors

- Pass the server message to the owner instead of working around it.
- "close and reopen <App>": the app was opened before the deploy and does not
  listen to the agent. Ask them to close and open it again, then `open_window`
  once more.
- "automation path rejected", "files confined" or file not found: the app only
  reads and writes inside `~/Drive/Documents`. Copy the file there.
- A server that dies on `initialize` with a flag error: the new app version
  changed `mcp`. Compare with `flatpak run --command=<app>-cli ai.storyteller.<app> mcp
  --help` and fix its line in `creative/apps`.

## New app

No new skill: just register it.

1. `flatpak install --user artcraft-oci ai.storyteller.<app>` (or through the
   ArtCraft Launcher).
2. One line in `creative/apps` in the dotfiles, with the flags from
   `<app>-cli mcp --help`: a free port if the app has a controllable window,
   `token` if the help asks for it, `--compact` if the tool list is huge,
   automation roots at `~/Drive/Documents` if it requires them.
3. `dotter deploy` on the fedora PC, `/mcp reload` in omp, then
   `o2ctl mcp mount <app>`.

Anything worth remembering about the new app goes in "Per-app notes", in a few
lines.

## Per-app notes

Traps the server does not tell you about. An app with no note works with the
steps above alone.

**VectorCraft**
- A new shape comes out with a black stroke: `paint.setStroke {ids, none:true}`.
- `object.rotate` with a positive angle turns counterclockwise on screen. Copy
  around a center: `{ids, angle, origin:[cx,cy], copy:true}`.
- `paint.setFill` on a group paints the children.
- Export at pixel size: `document.export {path, scale}`, scale in pixels per
  point (viewBox 1000 for 1024 px is 1.024).
- Icon and avatar: hand-written SVG (512 or 1024 grid, gradients,
  `feDropShadow`) that the app renders and exports. Check 16, 32 and 48 px side
  by side; a social avatar is a full square with the symbol at ~0.79 of the
  canvas, because the networks crop to a circle.
- Copying a shape from a bitmap: mask outline (`skimage.measure.find_contours`)
  and least-squares cubic fit, splitting where the error exceeds ~3 px. Never by
  eye.

**WordCraft**
- Position: `{"path":[block], "off":n, "story":"body"}`; table cell:
  `path:[block, row, column, 0]`.
- Replacing paragraphs: `select.range {anchor, focus}` and `text.insert {text,
  paragraphs:true}`. Edit from bottom to top so the indexes do not shift.
- An inserted table row inherits the Normal style: normalize with
  `para.alignLeft`, `para.indents` and `para.lineSpacing`.

**PhotoCraft**
- Only accepts paths inside `~/Drive/Documents`.
