# Voice and sound on the desktop

The Fedora desktop splits what you hear into four channels and controls what
the voice chat hears from you. Apps and settings only ever point at fixed
virtual nodes, so changing headsets never means editing config.

## Keys

| Key | Does |
| --- | --- |
| ALT+F1 (hold) | Push to talk: the mic is open while held, plus a 200 ms tail |
| ALT+F2 | Mute or unmute |
| ALT+F3 | Switch between Push to talk and Open mic |

The bar's Voice panel does the same with the mouse.

## States

| Mic icon tooltip | Mic | Meaning |
| --- | --- | --- |
| PTT | closed | Push to talk, waiting |
| Talking | open | Push to talk, key held |
| LIVE | open | Open mic |
| Muted · PTT | closed | Muted, returns to push to talk |
| Muted · Open | closed | Muted, returns to open mic (the word Open is red) |

The desktop starts in Push to talk, unmuted. While muted, ALT+F3 changes what
unmute returns to and ALT+F1 does nothing. A small red capsule with a mic in the top
right corner shows over fullscreen games whenever the mic is open.

## Where things live

| Piece | File |
| --- | --- |
| Game, Chat, Media, System sinks and the Mic source | `home/audio/pipewire/60-voice-nodes.conf` |
| New apps play into System | `home/audio/wireplumber/scripts/voice-default-channel.lua` |
| Bar widgets, panels, state | `home/noctalia/plugins/voice/` |
| Keys | `home/hypr/machine.lua` |
| Channel destinations chosen in the panel | `~/.local/state/voice/channels.json` |
| Which app plays into which channel | WirePlumber's own `stream-properties` |

Mic path: physical mic, EasyEffects (noise removal), `voice.mic`. Point
Discord, games and recorders at `Mic`. The mute lives on `voice.mic`, so it
works in every app at once.

## Adding a channel

1. Add a loopback block to `60-voice-nodes.conf` with `voice.<name>` and
   `voice.<name>.out`.
2. Add it to `pw.channels` in `home/noctalia/plugins/voice/lib/pw.luau`.
3. Restart PipeWire: `systemctl --user restart pipewire wireplumber`.
