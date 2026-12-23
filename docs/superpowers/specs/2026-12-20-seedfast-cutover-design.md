# seedfast replaces qBittorrent

## Intent

seedfast (github.com/raphael-soares/seedfast) becomes the torrent client on
the `home` machine: on the desktop, in the tray, as the magnet handler and as
the download client of Radarr and Sonarr. qBittorrent leaves the dotfiles and
the machine. This design depends on seedfast 0.2, described in
`docs/superpowers/specs/2026-12-20-setup-parity-design.md` of that repo, and
starts when it is released.

## Goals

- `dotter deploy` plus `media-deploy` on a clean machine ends with seedfast
  installed, themed, configured and wired to Radarr and Sonarr.
- The torrents the owner has today move over without downloading again.
- Every `media-*` script works against seedfast.
- No trace of qBittorrent left in the repo, the docs or the `midia` skill.

## Non-goals

- The torrent queue (20 downloads, 60 active). seedfast has none; accepted.
- The encryption preference.
- The cleanup rule that removes a torrent early when its swarm is large.
- Publishing the template to the Noctalia community catalog (a later step).

## Anti-goals

- A window where neither client is the download client, with grabs failing.
- Deleting qBittorrent's data before the import is confirmed.

## Approaches

**How the scripts talk to seedfast** (decided with the owner)

1. Same qBittorrent API paths, with a login. Picked: `qbt()` in
   `media-lib.sh` signs in as `media` with the password from `media.env` and
   keeps a cookie; callers do not change.
2. The `seedfast` CLI. Rejected: rewrites the scripts.

**How settings get there**

1. `media/seedfast/config.toml` holds only the keys the repo owns, and
   `media-deploy` hands it to `seedfast config apply`. Picked. A dotter symlink
   does not work: seedfast saves by renaming a new file over `config.toml`,
   which replaces the link. `categories.json` is applied through the API as
   today.

**How seedfast is installed**

1. The published Flatpak, in `media/flatpaks.txt`. Picked, so another machine
   reproduces it.

## Design

### Install and start

- `media/flatpaks.txt` gains the seedfast flatpakref; `qbittorrent` leaves
  `media/packages.fedora.txt`. `media-deploy` stops with a clear message when
  the installed seedfast is older than 0.2 (`flatpak info`), since 0.1 lacks
  the commands and routes used below.
- Hyprland does not run XDG autostart, so the line
  `hl.exec_cmd("qbittorrent --no-splash")` in `home/hypr/machine.lua` becomes
  `flatpak run io.github.raphael_soares.seedfast --start-hidden`. The entry in
  `media/autostart` changes the same way, for other desktops.
- The Noctalia dock pin in `home/noctalia/machine.toml` changes to seedfast.
- `media-watchdog` reopens seedfast hidden when it is not running.
- `set_magnet_default` points `x-scheme-handler/magnet` and
  `application/x-bittorrent` at seedfast.

### Theme

`hyprland/noctalia/base.toml` registers a user template for seedfast: the two
palette files are copied from the seedfast repo into
`hyprland/noctalia/templates/seedfast/` and named with `input_path_modes`,
output `$XDG_CONFIG_HOME/seedfast/themes/noctalia.json`, post hook
`flatpak run io.github.raphael_soares.seedfast reload-themes`, silent on
failure, and `requires_path = "$XDG_CONFIG_HOME/seedfast"` so the laptop,
which has no seedfast, skips it.
`docs/design-system.md` lists it with the other community apps. The
qBittorrent Noctalia theme (`~/.config/qBittorrent/noctalia`) goes.
`base.toml` has uncommitted edits by the owner; the change keeps them.

### Settings

`media/seedfast/config.toml` (paths as `~/...`, expanded on deploy), from
`media/qbittorrent/preferences.json`:

| qBittorrent | seedfast |
|---|---|
| `listen_port` 9386, `upnp` false | `engine.listen_port`, `engine.upnp` |
| `save_path` `~/Media/Downloads` | `engine.download_dir` |
| `export_dir` `~/Drive/Personal/Torrents` | `adding.torrent_copy_dir` |
| `excluded_file_names` | `adding.skip_patterns` |
| `add_trackers_url` | `adding.tracker_list_url` |
| `web_ui_username` `media`, port 8080 | `api.enabled`, `api.username`, `api.port`, `api.bind = "0.0.0.0"` |
| queue limits, encryption, auto TMM | dropped |

`media-deploy` compares those keys with the live
`~/.config/seedfast/config.toml` (a subset comparison, as the qBittorrent
preferences check does) and runs `seedfast config apply` when they differ.
`--check` only reports the difference. Keys the repo does not name (speed
limits, seeding goals, notifications) stay the owner's to change in the app.

`media/qbittorrent/categories.json` moves to `media/seedfast/categories.json`
unchanged and keeps being applied with `createCategory` and `editCategory`.
The removal branch drops the `setAutoManagement` call.

### Password

`media.env` renames `QBITTORRENT_WEBUI_PASSWORD` to `SEEDFAST_API_PASSWORD`.
In `ensure_env`: the generation pattern learns the new name, the old value is
carried over after the vault copy is restored, the old key is removed, and the
result is written back to the vault so the old name does not survive there.
`compose.yaml` and Configarr use the new name.

Configarr matches download clients by name and never deletes one, so a new
name would leave two clients on the same port. Before Configarr runs,
`media-deploy` renames the existing client in Radarr and Sonarr to `seedfast`
through their API (same id, so tracked downloads stay attached). Configarr
keeps `type: qbittorrent`.

The order in `media-deploy`, all through
`flatpak run --command=seedfast io.github.raphael_soares.seedfast`:

1. seedfast not answering on its socket: start it hidden (skipped under
   `--check` or without a display, as today) and wait for the socket.
2. `config apply` when the managed keys differ. This turns the API on.
3. Try a login. Only when it fails, pipe the password to `api-password` and
   log in again. The keyring cannot be read back, so the login is the check.

### Scripts

- `media-lib.sh`: `qbt()` signs in on first use and reuses the cookie in a
  file under `$XDG_RUNTIME_DIR`; a 403 signs in again once. `health` reports
  `seedfast:` lines.
- `media-deploy`: `seed_qbittorrent` and `configure_qbittorrent` become the
  seedfast equivalents described above.
- `media-cleanup`, `media-torrents`, `mediactl`: paths unchanged; comments and
  messages say seedfast. `media-cleanup` loses the swarm rule (`SEED_SWARM`,
  `num_complete`): seedfast has no seeder count. The rule, its variable and its
  test go; ratio and seeding days stay. Accepted by the owner.
- `media-watchdog.service`: the description.
- `tests/media_deploy.sh` and `tests/machines.sh` follow.

### Moving the torrents (once, by hand, in `media/manual.sh`)

1. Stop every torrent in qBittorrent and quit it.
2. Close the stray debug copy of seedfast running since 18/12 on the real
   profile, then start the Flatpak.
3. Settings > Import, folder `~/.local/share/qBittorrent/BT_backup`.
4. Compare counts and categories with what qBittorrent had; check that
   completed torrents show complete after the recheck.
5. Run `media-deploy`, then confirm Radarr and Sonarr test the client green.
6. Only then: `sudo dnf remove qbittorrent`, and remove
   `~/.config/qBittorrent` and `~/.local/share/qBittorrent`.

Steps 1 to 5 happen in one sitting so no grab lands in between.

### Docs and leftovers

- `docs/media.md`, `docs/home.md`, `docs/design-system.md`, `README.md` and
  the `midia` skill (its trigger text included) say seedfast and describe the
  new commands. Older specs under `docs/superpowers/specs/` are history and
  stay as written.
- The `qbittorrent-adwaita` repo is archived on GitHub after step 6.

## Decided by the builder

- Cookie file name and where the login retry lives.
- Symlink or seed for `config.toml`, per the check above.
- The exact autostart desktop file.

## Proof

- `tests/media_deploy.sh` and `tests/machines.sh` pass with the new names.
- On the machine: `media-deploy --check` reports no drift, `mediactl status`
  shows torrents and `health: ok`, a test grab from Radarr reaches seedfast in
  `Movies`, and the palette changes when Noctalia's does.
