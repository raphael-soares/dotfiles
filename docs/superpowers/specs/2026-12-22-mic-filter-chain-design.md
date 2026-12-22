# Mic: always open, one treatment in PipeWire

## Why

Push to Talk and Open Mic turned out not to be useful day to day. The owner
wants the plain default: the mic is open, and each app has its own mute. He talks
in game voice chat, which has no noise removal of its own, so he wants one
treatment for every app, applied once, so Discord, Teams, games and the clip
recorder all hear the same voice.

Easy Effects was dropped in #92 because it kept unlinking the mic during calls
(inactivity timer, presets that failed to load). It does not come back.

## Goals

- The mic is always open. No mode, no talk key, no mute in the plugin.
- One treatment chain, inside PipeWire, feeds the `Mic` source every app uses.
- A switch in the Voice panel turns the whole treatment off: `Mic` then carries
  the raw mic.
- "Hear Myself" plays `Mic` itself, so it is what the apps receive, treated or
  raw.
- Same behavior on Arch (laptop) and Fedora (desktop).

## Non-goals

- Any mute or push to talk. Apps mute themselves.
- Tuning the chain from the UI. Values live in a versioned config file; it is
  calibrated once.
- Merging the Voice panel into the Sound panel. Both widgets stay.
- Changing the channels (Game, Chat, Media, System), the output picker or the
  per-app mixer.

## Anti-goals

- A daemon outside PipeWire on the voice path (Easy Effects or similar).
- Switching the treatment by restarting PipeWire or by making apps change
  source.
- The voice getting treated twice (see Manual steps).

## Approaches

| | How | Verdict |
| --- | --- | --- |
| A. Switch what `Mic` listens to | A filter-chain node does the treatment and reads the picked mic. `voice.mic` stays the loopback apps use; the switch points `voice.mic.in` at the filter-chain output (on) or at the physical mic (off), with the same `pw-metadata target.object` the Input picker already uses | Picked |
| B. Bypass each plugin by its control | `Mic` is the filter-chain itself; off zeroes DeepFilterNet's attenuation and bypasses each LSP plugin | Rejected: each plugin has a different control, PipeWire's builtin filters have no bypass, and off is never truly raw |
| C. Two configs swapped by restarting PipeWire | | Rejected: cuts all sound on the machine, drops calls |

A keeps apps on one source forever, gives a truly raw off, and reuses the
existing target code in `core.luau`.

## Audio graph

```
picked physical mic --> voice.mic.filter (filter-chain) --+
        |                                                 |  on
        +------------------------------------------------+--> voice.mic.in --> voice.mic ("Mic") --> apps
                                  off                            (loopback)
```

- The filter-chain's capture side follows the picked mic, by serial, every
  snapshot, exactly like `voice.mic.in` does today (`applyInput`), with the same
  fallback (first USB mic, then any mic).
- The filter-chain's output is a source that must not show up as a choice in
  the Input picker or in apps' lists as a second "Mic"; it is internal.
- `voice.mic.in` points at the filter output when the treatment is on, at the
  picked mic when off.
- Startup no longer mutes `voice.mic`.

## Treatment chain

Same order and values as the old `Microphone` Easy Effects preset
(`git show 7ef8b382^:hyprland/easyeffects/Microphone.json`):

1. High-pass 80 Hz, x2 slope.
2. DeepFilterNet, attenuation limit 100 dB, min processing threshold -15 dB,
   max ERB and DF thresholds 35 dB, post-filter beta 0.02.
3. Compressor: downward, RMS, threshold -22 dB, ratio 3, knee -6 dB,
   attack 10 ms, release 120 ms, makeup +5 dB.
4. Limiter: threshold -1 dB, attack 5 ms, release 20 ms, lookahead 5 ms.

Compressor and limiter are LSP plugins (what Easy Effects ran); high-pass may be
PipeWire's builtin biquad. The mic is processed mono; the `Mic` source keeps its
current channel layout.

## Packages

- Arch: `deepfilternet-ladspa` and `lsp-plugins-ladspa` from extra, added to
  `hyprland/packages.arch.txt`.
- Fedora: `lsp-plugins-ladspa` in `hyprland/packages.fedora.txt`. DeepFilterNet
  has no Fedora package; `hyprland/manual.sh` prints the step that downloads the
  LADSPA `.so` from the DeepFilterNet GitHub release at a pinned version into
  `~/.ladspa` (or another path the filter-chain config names), following the
  syncfast Nautilus extension step already there.
- Plugin missing: PipeWire fails to load the filter-chain. The voice path must
  still work: the plugin treats a missing filter output as "off" and points
  `voice.mic.in` at the physical mic, and the Voice panel shows the switch
  disabled with "Noise removal unavailable".

## Plugin (Noctalia `raphael/voice`)

Removed:
- `F1` and `Alt+F1` binds in `hyprland/hypr/keymaps.lua`.
- `lib/state.luau` and the Push to Talk cases in `tests/voice_lib.lua`.
- In `core.luau`: talk/mode events, the 200 ms release tail, on/off sounds and
  `sounds/`, mode OSD, the startup mute, the `mic-indicator` layer and its
  `capture` event (and whatever sends `capture`, e.g. the screenshot script).
- `sections.voiceState` and its use in the Voice panel and the mixer's
  Microphone page, plus `monitorCard`'s dependency on the open state.
- Right-click on the voice widget.

Added:
- Treatment switch: a toggle row "Noise Removal" in the Input section of the
  Voice panel and of the mixer's Microphone page (next to "Hear Myself" in the
  mixer). Event `treatment on|off`. State saved in
  `~/.local/state/voice/treatment`; missing file means on.
- Voice widget: glyph stays `microphone`; tooltip says
  "Microphone: noise removal on" / "off" / "unavailable".

Changed:
- "Hear Myself" loops `voice.mic` instead of the picked physical mic, so it
  follows the switch.
- The mixer spectrum keeps reading the physical mic (it shows input level, not
  the result). *Designer's call.*

## Docs and memory

- Rewrite `docs/voice.md`: no keys section, states replaced by the switch, graph
  above, packages and the Fedora manual step.
- `plugin.toml` description drops push to talk and mute.
- The owner's saved decisions about Alt+F1, F1 push to talk and the mute button
  are obsolete; replace them with: mic always open, one PipeWire treatment, a
  switch that makes `Mic` raw.

## Manual steps (owner, once)

- Discord: input device `Mic`, Krisp off, echo cancellation and noise
  suppression off. Teams: noise suppression off. Games and GPU Screen Recorder:
  `Mic`.
- `manual.sh` lists these as reminders.

## Verification

- `tests/voice_lib.lua` keeps covering what remains (names, pw snapshot) and
  covers the target choice: on with filter present, off, on with filter missing.
- On the laptop: `pw-dump` shows `voice.mic.in` linked to the filter output,
  then to the physical mic after the switch; Hear Myself audibly changes; a
  Discord test call works in both states; `systemctl --user restart pipewire`
  brings the chain and the chosen state back.

## Left to the builder

- Exact filter-chain plugin labels and control names, and whether high-pass is
  builtin or LSP.
- Node names for the filter-chain (`voice.mic.filter*` suggested) and how it is
  hidden from pickers (`node.passive`, `media.class`, or a filter in
  `pw.sourceChoices`).
- File name of the new PipeWire config and its dotter entry.
- How "unavailable" is detected (filter node absent from the snapshot is
  enough).
