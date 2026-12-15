# Fedora mixer: channel strips panel

Builds on `2026-12-14-fedora-voice-sound-design.md` (channels, virtual mic,
voice keys) and `2026-12-14-fedora-voice-menus-design.md` (bar panels). Fedora
only, inside the existing `raphael/voice` Noctalia plugin.

## Intent

The bar panels (Sound, Voice) are for quick changes. Routing apps to channels,
per-app volume and checking where a sound comes from need one place that shows
everything at once. Today that is a list panel (apps, then channel outputs)
that makes the owner cross two lists. The owner wants a complete mixer in the
style of SteelSeries Sonar or Elgato Wave Link: one strip per channel, with
everything that belongs to the channel inside it.

Use: open it quickly, fix something, close it. It is not kept open next to the
game.

## Goals

- One panel with a strip per channel: Game, Chat, Media, System, plus a Mic
  strip.
- Each channel strip: channel icon and name, mute, volume slider with percent,
  live level meter, output select (Follow Output or a device), and the apps
  playing in it, each with icon, name and its own volume slider.
- Drag an app from one strip to another to change its channel.
- Mic strip: input select, input volume, live level meter, the voice state
  (Push to Talk, Talking, Open Mic, Muted, as the Voice panel shows it), noise
  removal on/off, "hear myself" on/off, and who is listening.
- Chat balance: one control under the strips that trades Game against Chat.
- Opened from the control center (a Mixer shortcut) and from a Mixer button in
  the Sound and Voice panels.
- The Sound bar panel slims down to Output only (volume, mute, device) plus
  the Mixer button. Channel sliders live only in the mixer.

## Non-goals

- A separate window (not in Alt Tab, not tiled). Decided: Noctalia panel.
- Vertical faders. Tried: Noctalia has no vertical slider and a rotated one did
  not lay out right. Decided: horizontal sliders inside the strips.
- A keyboard shortcut for the mixer. Decided: opened from menus only.
- Per-channel equalizer (EasyEffects covers it) and separate mixes for
  recording or streaming.

## Anti-goals

- Anything that routes or switches by rule. New apps still land in System and
  the owner moves them; WirePlumber remembers.
- A second owner of the channel or mic nodes. The plugin's core stays the only
  writer of voice state; the mixer sends requests to it like the bar panels do.
- Abbreviations in UI text ("Push to Talk", "Microphone", not "PTT", "Mic").

## Constraints

- Noctalia v5.7 declarative plugin UI: `ui.slider` is horizontal only;
  `ui.dragSource`/`ui.dropZone` exist (plugin_api 38); `ui.progress` serves as
  a meter; panels size with `width` and `height = "content"` up to
  `max_height`.
- Panel look follows the existing plugin: floating panel, cards in
  `surface_container_high` with `outline_variant` border, selects on the card,
  the `rows.volume` pattern (icon left of the slider, percent right).
- English for all text and names; no dashes as punctuation.
- Channel nodes are `voice.game`, `voice.chat`, `voice.media`,
  `voice.system`; virtual mic `voice.mic`; state and requests already flow
  through `core.luau` (`request.luau`, `noctalia.state`).

## Approaches considered

| Approach | Trade-off | Outcome |
|---|---|---|
| Large Noctalia panel with strips | Same code, look and state owner; can't be tiled or Alt Tabbed | **Picked** |
| Own window (GTK) talking to the plugin | Real window, but a second program and a second toolkit to keep in sync | Rejected: owner wants open, fix, close |
| Adopt sink, Sonux or linux-sonar | Ready-made Sonar clones with a window | Rejected: each wants to own channels and mic, none has push to talk |
| Vertical faders via rotated slider | Mixing desk look | Spike failed to lay out; owner chose horizontal |

## Decided details

- Layout: strips side by side in one row, Mic strip last and visually set
  apart. Chat balance under the Game and Chat strips or across the bottom.
- Apps routed straight to a device or to no channel show in a "Not in a
  channel" area below the strips, only when there are any, and can be dragged
  into a strip.
- The existing uncommitted list mixer (`mixer-panel.luau`, `mixer-shortcut`,
  the `app-volume` request and per-app volume in `pw.snapshot` with its test)
  is the starting point: the shortcut, request and snapshot volume stay; the
  list layout is replaced by strips. *Designer's call.*
- Meters run only while the mixer is open (one capture per channel monitor and
  one for the mic, as the Voice panel meter already does) and stop on close.
  Apps get no meter. *Designer's call.*
- Chat balance: the plugin keeps each fader's value; balance at center leaves
  both as set; moving toward Chat lowers Game's applied volume and the other
  way lowers Chat's, down to silence at the end. The faders keep showing what
  the owner set. Balance resets to center when the plugin starts.
  *Designer's call.*
- Volumes: the channel fader sets the channel node's volume; an app's slider
  sets the volume of that app's own streams (the existing `app-volume`
  request, `wpctl` on the stream ids); the two multiply as PipeWire already
  does. *Designer's call.*
- Chat balance lives in core: core keeps the Game and Chat fader values and
  writes fader times balance factor to the nodes. The strips show the stored
  fader values. When the plugin starts, and when balance returns to center,
  core writes the raw fader values back, so a restart never leaves a channel
  turned down. *Designer's call.*
- Noise removal is the `deepfilternet#0` stage of the input preset (today
  named `Microfone`; it gets an English name, `Microphone`). Off means that
  stage is bypassed and the rest of the chain (filter, compressor, limiter)
  keeps running. EasyEffects' global bypass is not used because it also hits
  the output side. The toggle reads its state from the preset. *Designer's
  call.*
- "Hear myself" is a PipeWire loopback from `voice.mic` to the current Output
  with a fixed node name. It turns off when the mixer closes, and the plugin
  removes any leftover one when it starts. *Designer's call.*
- Who is listening is the existing `audio.listeners` list ("In use by").
- Drag: the app's icon is the grip (`ui.dragSource` with the row as preview),
  so the app's slider keeps working; each strip is a `ui.dropZone` covering
  the whole strip, so a strip with no apps still accepts a drop.
  *Designer's call.*
- Output select per channel reuses the existing `channel` request and its
  "Follow Output" target.

## Left to the builder

- Panel width and strip width so five strips fit on the 1920 px wide monitor
  at 1x scale; scroll inside a strip when it has many apps.
- How noise removal on/off and "hear myself" are carried out (EasyEffects
  input bypass, a PipeWire loopback to the current Output), as long as they
  show their real state and "hear myself" turns off when the mixer closes.
- Glyph choices beyond the existing channel glyphs.
- Removing the routing code left unused in the Sound panel.
