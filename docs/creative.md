# ArtCraft apps in omp

omp drives the ArtCraft Crafting Apps (Flatpaks installed with the ArtCraft
Launcher). By default the agent works without a window, on files in
`~/Drive/Documents` (`~/Documents` links there; the apps get the real path).
When the owner asks to see the work, the agent calls `open_window`: the app opens
on the saved file, and from then on the agent and the owner edit the same
document, with one History and one Ctrl+Z. When the owner closes the window, the
agent goes back to working without one and reopens the saved file.

The `creative` module (only on `fedora`) has one table, `creative/apps`, a proxy,
`craft-mcp`, and a deploy step, `creative-deploy`. Design:
[`superpowers/specs/2026-11-24-craft-apps-mcp-design.md`](superpowers/specs/2026-11-24-craft-apps-mcp-design.md).

## The apps

| App | Port | Token | Notes |
|---|---|---|---|
| VectorCraft | 7979 | no | |
| LightCraft | 7980 | no | `--compact` (409 tools otherwise) |
| PhotoCraft | 7981 | yes | automation roots on `~/Drive/Documents`, its CLI refuses absolute paths without them |
| WordCraft | none | no | windowless only: 0.18.1 keeps the window's key per Flatpak instance, so the server cannot find it, and upstream refuses `--connect` for now (wordcraft#7124) |
| GridCraft | 7983 | yes | |
| FilmCraft | 7984 | yes | |
| EffectCraft | 7985 | no | |
| SoundCraft | 7986 | no | |
| PdfCraft | none | no | windowless only, `--compact` |

The ports listen on 127.0.0.1 only. A token is a 64 hex value generated on the
first deploy and kept on every later one.

## How it works

The deploy registers `craft-mcp <app>` for each installed app with
`enabled: false`, so no app weighs on a session until the agent runs
`o2ctl mcp mount <app>`. The proxy runs the app's own MCP server
(`<app>-cli mcp`) without a window and adds one tool, `open_window`.

`open_window {path}`:

- if the app is already open and listening, the proxy joins that window;
- if the app is open but not listening (opened before the deploy), it answers
  "close and reopen";
- otherwise it opens the app on `path` and waits up to 30 s for the port.

Then the proxy swaps the windowless server for one connected to the window, and
omp refreshes the tool list. Unsaved work in the windowless engine does not
travel, so the agent saves first and passes that path.

Before each request in connected mode the proxy checks the port. When it stops
answering (the owner closed the window), the proxy goes back to the windowless
server and fails that one call with "Open <path> to continue".

## Where things live

| What | Path |
|---|---|
| App table | `creative/apps` |
| Proxy and deploy step | `creative/bin` → `~/.local/bin` |
| Port, token, `~/Drive/Documents` access | `flatpak override --user --show ai.storyteller.<app>` |
| omp server list | `~/.omp/agent/.mcp.json`, written by the deploy for installed apps |
| App output when the proxy opens a window | `~/.local/state/dotfiles/creative/<app>.log` |
| Files the agent works on | `~/Drive/Documents` |

## Add an app

Install it with the ArtCraft Launcher or
`flatpak install --user artcraft-oci ai.storyteller.<app>` (the remote is
`https://getartcraft.com/artcraft-oci.flatpakrepo`), add one line to
`creative/apps` (the fields come from `<app>-cli mcp --help`), run
`dotter deploy`, then `/mcp reload` and `o2ctl mcp mount <app>` in omp. An app
installed after the deploy only exists in omp after the next deploy. The `artcraft` skill covers every
app; a new one needs no skill of its own.

## Close and reopen

The app reads its port from the Flatpak override when it starts. A window opened
before the first deploy does not listen, and `open_window` says so. Closing and
reopening the app fixes it, from the menu or by asking the agent again.
