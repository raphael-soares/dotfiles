# Voice and sound

Both machines split what you hear into four channels and give every app the same
treated mic. Apps and settings only ever point at fixed virtual nodes, so changing
headsets never means editing config.

## The mic

The mic is always open; each app mutes itself. One treatment runs inside PipeWire
and feeds `Mic`, so Discord, Teams, games and recorders all hear the same voice:

```mermaid
flowchart LR
  phys[picked mic] --> filter["voice.mic.filter: high-pass, DeepFilterNet, compressor, limiter"]
  filter -->|Noise Removal on| mic[Mic]
  phys -->|Noise Removal off| mic
```

The mic icon on the bar opens its panel: the spectrum of the raw mic, the input
volume and picker, Noise Removal, Hear Myself (plays Mic back while the panel is
open) and which apps are using the mic. Noise Removal starts on and is saved in
`~/.local/state/voice/treatment`. When the DeepFilterNet plugin is missing, the
switch reads "Noise removal unavailable" and Mic carries the raw mic.

The Input picker points the filter and `voice.mic.in` at one physical mic. With no
pick, or while the picked one is unplugged, it takes the first USB mic, then any mic.

## App settings

`Mic` is the system's default input, so apps left on Default already get it. Set
once per machine, so nothing treats the voice twice:

| App | Setting |
| --- | --- |
| Discord | Input device `Mic`; Krisp, echo cancellation and noise suppression off |
| Teams | Input `Mic`; noise suppression off |
| Games, GPU Screen Recorder | Input `Mic` |

## Where things live

| Piece | File |
| --- | --- |
| Game, Chat, Media, System sinks and the Mic source | `hyprland/audio/pipewire/60-voice-nodes.conf` |
| Mic treatment (filter-chain) | `hyprland/audio/pipewire/61-voice-mic-filter.conf` |
| New apps play into System | `hyprland/audio/wireplumber/scripts/voice-default-channel.lua` |
| Bar widgets, panels, state | `hyprland/noctalia/plugins/voice/` |
| Channel destinations chosen in the panel | `~/.local/state/voice/channels.json` |
| Mic picked in the panel | `~/.local/state/voice/input` |
| Noise Removal on or off | `~/.local/state/voice/treatment` |
| Which app plays into which channel | WirePlumber's own `stream-properties` |

Packages: Arch takes `deepfilternet-ladspa` and `lsp-plugins-ladspa` from the
official repos. Fedora installs `lsp-plugins-ladspa`, and `manual.sh` prints the
command that downloads DeepFilterNet's LADSPA plugin from its release.

## Adding a channel

1. Add a loopback block to `60-voice-nodes.conf` with `voice.<name>` and
   `voice.<name>.out`.
2. Add it to `pw.channels` in `hyprland/noctalia/plugins/voice/lib/pw.luau`.
3. Restart PipeWire: `systemctl --user restart pipewire wireplumber`.
