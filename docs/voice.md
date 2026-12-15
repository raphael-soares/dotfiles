# Voice and sound

Both machines split what you hear into four channels and control what
the voice chat hears from you. Apps and settings only ever point at fixed
virtual nodes, so changing headsets never means editing config.

## Keys

| Key | Does |
| --- | --- |
| ALT+F1 (hold) | Push to talk: the mic is open while held, plus a 200 ms tail |
| ALT+F3 | Switch between Push to talk and Open mic |

The bar's Voice panel does the same with the mouse; right-clicking the mic icon
switches the mode like ALT+F3.

## States

| Mic icon tooltip | Mic | Meaning |
| --- | --- | --- |
| PTT | closed | Push to talk, waiting |
| Talking | open | Push to talk, key held |
| LIVE | open | Open mic |

Each session starts in Push to talk. There is no separate mute: going back to
Push to talk is how the mic closes. A red mic icon in the top right corner shows
over fullscreen games whenever the mic is open.

## Where things live

| Piece | File |
| --- | --- |
| Game, Chat, Media, System sinks and the Mic source | `hyprland/audio/pipewire/60-voice-nodes.conf` |
| New apps play into System | `hyprland/audio/wireplumber/scripts/voice-default-channel.lua` |
| Bar widgets, panels, state | `hyprland/noctalia/plugins/voice/` |
| Keys | `hyprland/hypr/keymaps.lua` |
| Channel destinations chosen in the panel | `~/.local/state/voice/channels.json` |
| Mic picked in the panel | `~/.local/state/voice/input` |
| Which app plays into which channel | WirePlumber's own `stream-properties` |

Mic path: physical mic, `voice.mic`, with no processing in between: Discord and
Teams remove noise themselves. Point Discord, games and recorders at `Mic`. The
mute lives on `voice.mic`, so it works in every app at once.

The Input picker points `voice.mic.in` at one physical mic. With no pick, or
while the picked one is unplugged, it takes the first USB mic, then any mic.

## Adding a channel

1. Add a loopback block to `60-voice-nodes.conf` with `voice.<name>` and
   `voice.<name>.out`.
2. Add it to `pw.channels` in `hyprland/noctalia/plugins/voice/lib/pw.luau`.
3. Restart PipeWire: `systemctl --user restart pipewire wireplumber`.
