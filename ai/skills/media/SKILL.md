---
name: media
description: >
  Use for anything about the owner's local Netflix (Jellyfin, Radarr, Sonarr,
  Bazarr, seedfast on the fedora PC, the Stremio Arr Pick plugin): find or add
  a movie, series or anime; subtitles and audio; delete; what they watched and
  recommendations; stalled downloads; what the stack did or why something
  broke.
---

# Local Netflix

Everything goes through `mediactl` (on PATH, from the dotfiles' `media/bin`).
It only runs on the `fedora` PC. For what `mediactl` does not cover,
`source ~/.local/bin/media-lib.sh` gives
`api <radarr|sonarr|prowlarr|bazarr|jellyfin> <METHOD> <path>` and
`qbt <path>`, already authenticated. How the stack works: the dotfiles'
`docs/media.md`.

Nothing downloads by itself. The owner picks each release in Stremio Enhanced
with the Arr Pick plugin: the round download button next to play, on a Torrentio
line, or "Baixar" in the right-click menu. The plugin adds the title to Radarr
or Sonarr and sends that release. The button shows progress, and clicking it
again stops the download. You do not pick a release.

Stremio and the plugin live only on fedora (`media` module); the laptop has
neither. The plugin comes from the private repository
`raphael-soares/stremio-arr-pick` (`missing.sh media` shows the
`gh release download`) and has four settings: URL and API key of Radarr
(`http://127.0.0.1:7878`) and of Sonarr (`http://127.0.0.1:8990`), keys in
`media.env`.

## Commands

| I want | Command |
|---|---|
| Find a title and see if it is already in the library | `mediactl search "dune"` |
| Add without downloading | `mediactl add movie tt1160419` / `mediactl add tv 76885 1,2` |
| File, quality, size, audio and subtitle of what is already there | `mediactl info "la haine"` / `mediactl info jojo` |
| Audio languages in Jellyfin | `mediactl audio "Frightening Monsters"` |
| Subtitles: what is missing in the whole library, or for one title | `mediactl subs` / `mediactl subs jojo` |
| Downloads | `mediactl queue` |
| Disk, tags, downloads, health and the week's failures | `mediactl status` |
| What the stack did and what failed, with time | `mediactl log` / `mediactl log 200` |
| What each person watched last | `mediactl watched 30` |
| Delete the file and do not download again | `mediactl delete "dune"` / `mediactl delete jojo 6 1` |
| Force-import a download | `mediactl import jojo ~/Media/Downloads/Shows/<folder> --grep S06E10` |

## Flows

- **Request:** tell the owner to open the title in Stremio and click the version
  they want. It takes about a minute between 100% in `queue` and the item
  showing up in Jellyfin.
- **Add without downloading** (to follow or download later): `search` gives the
  id (imdb for a movie, tvdb for a series), then `add`. Every series, anime
  included, goes to `~/Media/Shows`; anime gets the anime type by genre.
- **Recommend:** start from `watched` (the real taste) and `search` to know what
  is already there. Propose; the owner downloads, through Stremio.
- **Something did not show up or broke:** `status`, then `log`. A download
  stalled for 6 h, or a 4K that would take over 12 h, leaves the queue and
  seedfast by itself (`media-torrents`) and the owner gets a notice to pick
  another version. A stuck import (`importPending`/`importBlocked`): `import`.
- **Delete:** it is irreversible and only with the owner's explicit confirmation
  for that title. It can also be done in Jellyfin itself; either way the item
  stops being watched and the torrent leaves through the cleanup.

## Dubbed

The release name rarely says "PT-BR". After the download, check with `audio` or
`info`. If the expected audio did not come, the file must go first (`delete`,
with the owner's confirmation), because the Manual profile does not swap files;
then the owner picks another version in Stremio.

## Common errors

- `info`, `subs`, `import` and `delete` need the title in Radarr or Sonarr. The
  term matches the first title that contains it, movie before series; be
  specific.
- "has no Manual profile": the profile comes from configarr; run
  `media-deploy ~/.dotfiles`.
- Do not change configuration through the API by hand: it comes from the repo
  (`media/configarr`, `media/bin/media-deploy`) and the daily check reports the
  difference. Change the repo and run `media-deploy ~/.dotfiles`.
