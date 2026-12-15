# Voice and sound

Both machines split what you hear into four channels and control what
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

Each session starts in Push to talk, unmuted. While muted, ALT+F3 changes what
unmute returns to and ALT+F1 does nothing. A red mic icon in the top
right corner shows over fullscreen games whenever the mic is open.

## Where things live

| Piece | File |
| --- | --- |
| Game, Chat, Media, System sinks and the Mic source | `hyprland/audio/pipewire/60-voice-nodes.conf` |
| New apps play into System | `hyprland/audio/wireplumber/scripts/voice-default-channel.lua` |
| Bar widgets, panels, state | `hyprland/noctalia/plugins/voice/` |
| Keys | `hyprland/hypr/keymaps.lua` |
| Channel destinations chosen in the panel | `~/.local/state/voice/channels.json` |
| Which app plays into which channel | WirePlumber's own `stream-properties` |

Mic path: physical mic, EasyEffects (noise removal), `voice.mic`. Point
Discord, games and recorders at `Mic`. The mute lives on `voice.mic`, so it
works in every app at once.

The EasyEffects input preset `Microphone` lives in `hyprland/easyeffects/`. Deploy
copies it to a machine that has none and turns on `processAllInputs`, so the mic is
cleaned even when no app records it; after that the plugin owns the copy. Easy Effects
runs as the user unit `easyeffects.service`, which brings it back when PipeWire restarts.

## Adding a channel

1. Add a loopback block to `60-voice-nodes.conf` with `voice.<name>` and
   `voice.<name>.out`.
2. Add it to `pw.channels` in `hyprland/noctalia/plugins/voice/lib/pw.luau`.
3. Restart PipeWire: `systemctl --user restart pipewire wireplumber`.
