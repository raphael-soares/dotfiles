# Voice and sound on both machines

The voice and sound setup from `2026-12-14-fedora-voice-sound-design.md` moves from
the Fedora-only `home` module to the shared `hyprland` module, so the Arch laptop gets
the same channels, virtual Mic, keys, panels and noise removal.

## What moves

| Piece | From | To |
|---|---|---|
| Noctalia plugin | `home/noctalia/plugins/voice/` | `hyprland/noctalia/plugins/voice/` |
| PipeWire nodes, WirePlumber hook | `home/audio/` | `hyprland/audio/` |
| ALT+F1, F2, F3 binds | `home/hypr/machine.lua` | `hyprland/hypr/keymaps.lua` |
| Widgets, plugin enable, hidden Audio tab, Mixer tile | `home/noctalia/machine.toml` | `hyprland/noctalia/base.toml` |

The laptop's top bar swaps `volume` and `input_volume` for `voice` and `sound`.
Fedora keeps its bottom bar, the top-center OSD and the A2DP-only Bluetooth rule.

## Easy Effects

- The `Microphone` input preset (filter, DeepFilterNet, compressor, limiter) is
  versioned in `hyprland/easyeffects/Microphone.json`. Deploy copies it only when the
  machine has none, because the plugin rewrites it when Noise Removal is switched and
  a symlink would dirty the repo.
- Deploy sets `processAllInputs=true` and `lastLoadedInputPreset=Microphone` in
  `easyeffectsrc`. Easy Effects rewrites that file on exit, so deploy stops it, edits
  the file and starts it again under Hyprland.

## Not changing

- The laptop's lock hook still mutes the speaker by its device name; channels play
  into that device, so it still silences them.
- The mic indicator layer keeps `exclusive_zone = 0`, which already puts it below a
  top bar.
