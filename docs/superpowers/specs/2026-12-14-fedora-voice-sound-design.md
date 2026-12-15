# Fedora: Voice and Sound

## Intent

The Fedora desktop (host `fedora`) is for playing games while talking and for
watching, not for work. Today it mirrors the work setup. This design makes the
Fedora layer diverge in two areas:

- **Voice**: a global microphone control with push to talk, mute and open mic,
  driven by keys and by the bar, with a state that is always visible.
- **Sound**: fixed audio channels (Game, Chat, Media, System) and an easy,
  manual choice of output and input device, so that swapping headsets, using a
  separate mic or switching to speakers needs no config edit.

Plus a bottom, floating bar with compact clock.

## Goals

- One place decides whether the owner's voice leaves the PC: a virtual `Mic`
  source after EasyEffects. Discord, Overwatch and the clip recorder stay
  unmuted and open in their own settings forever.
- Every key action can also be done from the bar, and vice versa.
- Plug and play: no app and no config names a physical device, except fixes
  for a specific device's defects (`55-fuxi-soft-mixer.conf`).
- Everything versioned in `~/.dotfiles`, in English.

## Non-goals

- Automatic device switching on plug. Nothing picks a device by rule. New
  devices just show up in the lists; the owner picks.
- Per-app routing rules. Apps land in a default channel; the owner moves one
  once and WirePlumber remembers it.
- Bluetooth microphones. Bluetooth stays output only
  (`53-bluetooth-a2dp-only.conf` stays as is).
- Discord in-game overlay (Discover). Separate discussion.
- Changes to the laptop (`arch`). Base config shared with it stays unchanged
  unless the change is harmless there.

## Anti-goals

- The mic open without the owner knowing. Any design that can leave the mic
  open silently is wrong even if it works otherwise.
- A second mixer app with its own window competing with the bar.
- Rule lists that need maintenance.

## Constraints

- Hyprland 0.57 with Lua config; Noctalia v5.7 (plugin_api up to 39 per docs;
  check the installed version supports the APIs used). PipeWire 1.6.12,
  WirePlumber 0.5.19, EasyEffects 8.3.3 as Flatpak.
- Fedora-only pieces live in the `home` module (`home/hypr/machine.lua`,
  `home/noctalia/machine.toml`, new files under `home/`). Shared pieces in
  `hyprland/` and `desktop/` only when harmless on the laptop.
- All names, UI text, notifications and comments in English.
- Keyboard: Ajazz AK820 Pro. F1 to F3 may send media keys depending on Fn
  Lock; verify what the system receives.

## Approaches considered

| | Chosen | |
|---|---|---|
| **B. A Noctalia plugin owns the voice state** | yes | Keys go through `noctalia msg plugin raphael/voice:<event>`. Fully integrated in the shell. Owner's pick: wants it integrated in Noctalia. |
| A. A `voicectl` CLI owns the state, Noctalia only shows it | no | Survives a Noctalia crash and is testable from a terminal, at the cost of one more piece. Recommended, not picked. |
| C. Sink (NC1107/sink, a Sonar clone) | no | Own window, duplicates EasyEffects on the mic, no push to talk, young project (v0.1.42, one maintainer). |

Consequence of B that the build must handle: if Noctalia is not running, keys
do nothing and the mic stays in its last state. See "Safety" below.

## Audio graph

```
apps --> Game | Chat | Media | System   (virtual sinks, always exist)
             each channel --> its target (default: follows the default output)
default output = the device the owner picked in Sound

input device (picked in Voice) --> EasyEffects (input pipeline) --> easyeffects_source
easyeffects_source --> Mic (virtual source, carries the mute) --> Discord, Overwatch, GSR
```

- Channels and `Mic` are static PipeWire config (loopback or null sink, the
  builder picks), versioned, Fedora only. They exist from login.
- A channel's target is either "Output" (follows the default sink) or a fixed
  device the owner picked in the Sound panel. The choice persists.
- New apps default to `System`. Moving an app to a channel in the Sound panel
  persists through WirePlumber's stream memory, keyed by app, never by device.
- `Mic` becomes the default source, so any new app gets the treated, muteable
  mic.
- The Input picker in the Voice panel sets which physical source EasyEffects
  reads (EasyEffects' own input device setting, or the target of its capture
  stream). That is a runtime choice the owner makes, stored by the app; no file
  in the dotfiles names the device. The stale
  `inputDevice=...Fuxi-H3-00.mono-fallback` goes away. `Mic` stays the default
  source, so EasyEffects must never take `Mic` (or itself) as input. Output
  processing stays off as today (`processAllOutputs=false`). *Designer's call.*
- Clean up WirePlumber state that pins apps or roles to devices
  (`easyeffects_sink` for Zen, the `Music` role on the Bluetooth speaker).
- The virtual nodes (channels, `Mic`, `easyeffects_*`, Sunshine sinks) must not
  appear as choices in the Output and Input lists.
- Unplugging the current device falls back to the previous one (WirePlumber
  default behavior; keep it).
- Sunshine streaming (`remote-serving` swaps the default sink) keeps working:
  channels set to "Output" follow the default; channels set to a fixed device
  keep it. *Designer's call.*

## Voice

### States

| State | Mic | Bar icon | Color |
|---|---|---|---|
| Muted (return mode PTT) | closed | `Muted · Push to Talk` | gray |
| Muted (return mode Open) | closed | `Muted · Open Mic` | gray, "Open" red |
| PTT | closed | `Push to Talk` | normal |
| Talking | open while ALT+F1 held | `Talking` | red |
| LIVE (open mic) | open | `LIVE` | red, filled |

### Keys (Fedora only)

| Key | Action |
|---|---|
| ALT+F1 hold | talk while held in PTT. Releasing **either** ALT or F1 closes the mic. Mic closes about 200 ms after release, to avoid cutting the last word. Does nothing while muted. |
| ALT+F2 | toggle mute. Unmute returns to the previous mode (PTT or Open). |
| ALT+F3 | toggle mode PTT / Open. While muted it changes the return mode without unmuting. |

- At login: PTT, not muted, mic closed.
- Every state change: short sound and the Noctalia OSD (`Mic: LIVE`,
  `Mic: Muted`, ...). Unmuting into Open must show the OSD.
- While the mic is open (Talking or LIVE): a small red dot overlay above
  fullscreen games (plugin layer on the `overlay` layer), since the bar is
  hidden in fullscreen.

### Mic state and safety (consequence of approach B)

- "Mic open" means the `Mic` node's mute flag is off; "closed" means it is on.
  Volume is not used for muting. *Designer's call.*
- The plugin owns mode (PTT or Open), muted, and the return mode; it writes
  them to a small state file under `$XDG_RUNTIME_DIR` so a hot reload keeps the
  UI right. PipeWire's mute flag is the truth for "open or closed". *Designer's
  call.*
- When the plugin starts (login, Noctalia restart, hot reload) it forces the
  safe state: PTT, not muted, mic closed.
- **No guard outside Noctalia** (owner's decision, risk accepted): if Noctalia
  is dead or stalled, keys do nothing and the mic stays as it was. Hyprland
  bindings only send `noctalia msg plugin ...`; they never touch PipeWire.

## Bar

Fedora only, in `home/noctalia/machine.toml`:

- Position bottom, floating with 6 px gap to the bottom and sides, height 44,
  corner radius 12 (same as windows), subtle shadow on, keep the current thin
  border. If 6 px looks cramped it may go to 10 px, with Hyprland `gaps_out`
  raised to match on Fedora only.
- Start: workspace (as today). Center: Fedora control center icon and the
  taskbar (as today). End: tray, notifications, **Voice**, **Sound**, clock.
- Removed from the Fedora bar: clipboard, battery, the native volume widget
  (replaced by Sound). Bluetooth stays only while a device is connected.
- No auto-hide.
- Clock: two lines, `21:30` over `Sun 14/12`, English; tooltip
  `Sunday, December 14, 2026`; click opens the calendar as today.
- OSD moves to top center (Fedora). The `move-hyprland-run` window rule
  (`move = "20 monitor_h-120"`) must clear the bottom bar on Fedora.
- The Audio tab leaves the control center on Fedora.

## Sound and Voice widgets and panels

Same gestures on both icons: left click opens the panel, right click mutes
(sound or mic, the latter same as ALT+F2). Mouse wheel changes master volume
on Sound only; it does nothing on Voice, on purpose.

**Sound** icon: shows the volume and the kind of device in use (headphones,
speakers, Bluetooth, monitor).

**Sound** panel ("what you hear"):

```
Output  [ Fuxi-H3 Headphone v ]
Volume  ------------------- [Mute]
Game    -------------- [ Output v ]
Chat    -------------- [ Output v ]
Media   -------------- [ Speakers v ]
System  -------------- [ Output v ]
Apps
  Overwatch  [ Game v ]
  Discord    [ Chat v ]
  Spotifast  [ Media v ]
```

**Voice** panel ("what leaves you"):

```
Push to talk, mic closed
[* Push to talk | Open mic ]   [Mute]
Input  [ Fuxi-H3 Microphone v ]
Mic level  ||||||.......
Listening: Discord, Overwatch, GSR
ALT+F1 talk   ALT+F2 mute   ALT+F3 mode
```

- No push-to-talk button in the panel (holding a mouse button to talk is not a
  real use).
- "Listening" lists apps with an active stream from `Mic`.

## Left to the builder

- PipeWire mechanism for channels and `Mic` (loopback, null sink plus
  loopback, filter chain), and how a channel follows the default output.
- How EasyEffects' input is switched (see Audio graph for the constraint).
- How the plugin watches PipeWire (stream of `pw-dump --monitor`, `pactl
  subscribe`, polling) and how it changes state (`wpctl`, `pactl`, metadata).
- Where the channel targets persist.
- Plugin layout (one plugin `raphael/voice` with widgets for Sound and Voice,
  two panels, a layer, a service entry if needed), placed in `home/` since it is
  Fedora only.
- Sounds for state changes.
- ALT+F1 press to mic open should stay under about 50 ms so the first syllable
  is not cut. Measure it. If `noctalia msg` cannot meet it, stop and report back
  (the owner ruled out bypassing Noctalia).
- F1 to F3 are bound as function keys; the owner keeps Fn Lock so they arrive
  as F1 to F3. Verify with `wev` before binding.
- If an API the plugin needs (layer on `overlay`, `noctalia.osd.show`,
  `runStream`, `sound`) is missing in the installed Noctalia, stop and report
  back rather than working around it.
- Apps that WirePlumber cannot tell apart (same app name) may share a channel
  memory; acceptable.
