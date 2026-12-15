# Voice and Sound menus, redesigned

Follow-up to `2026-12-14-fedora-voice-sound-design.md` (PR #87).

## Why

The first Sound and Voice panels show everything at once with equal weight:
a dropdown on every row, accent-colored section titles, raw process names
(`spotifast.soloist.da8eb426...`), status sentences and a key-hint footer.
They read as generated, not designed. The owner wants them organized the way
macOS organizes its Sound and Microphone menus in Control Center: the quick
menu holds what is used every day, the rest sits one step away.

## Goals

- Sound menu: master volume, output list, the four channels with their apps
  grouped under each, and a "Channel Outputs" entry.
- Voice menu: a state block, mode, mute, input list, and who is using the mic.
- Every action reachable by key stays reachable by mouse.
- The overlay above fullscreen games reads as "mic open", not "screen
  recording".

## Non-goals

- No change to the audio graph, the mic state table, the keys or the core
  service contract.
- No new settings in Noctalia's settings window.

## Anti-goals

- A red dot anywhere: on Linux it means screen recording (GSR, OBS).
- Dropdowns for choices made daily.
- Status written as sentences ("Push to talk, mic closed").

## Decisions

| Decision | Reason |
| --- | --- |
| Device lists (output, input) are rows with the device icon and a check mark on the current one; one click switches | Daily choice; a dropdown hides the options |
| Apps are listed under the channel they play into, by display name with their app icon | Shows who plays where without opening anything |
| Clicking an app reveals a Game, Chat, Media, System segmented control right under it | Same control as the mic mode; native context menus only open from right click |
| Channel destinations move to a "Channel Outputs" view inside the Sound panel, opened from a footer row, with a back arrow | Changed rarely; Noctalia's settings window cannot hold it because plugins cannot write config and destinations are live state |
| Shortcuts sit in muted text at the right of their action (Push to Talk `Alt F1`, Open Mic, mode switch `Alt F3`, Mute `Alt F2`); the key-hint footer goes | macOS menu convention |
| Voice opens with a state block: mic glyph in a circle colored by state, mode as title, one hint line ("Hold Alt F1 to talk"); the mic level is a thin ring around the circle | State as an object, not a sentence |
| "In use by Discord, Overwatch" appears only when something records the mic, with a small mic glyph; hidden otherwise | Apple hides the line when nobody listens |
| Visuals follow Noctalia's own panels (control center Audio, Bluetooth): primary panel title, bordered cards with a bold title and subtitle, list items on a raised fill | The owner wants the macOS flow with Noctalia's look |
| The fullscreen overlay becomes a small capsule with a mic glyph, red while the mic is open, gone when closed | Red dot reads as screen recording |
| Bar widget click actions move from `home/noctalia/machine.toml` to the plugin manifest's `[widget.actions]` | Their proper home; panels still open next to the icon |

## Approaches considered

1. **Drill-down inside the Sound panel (picked).** One panel, still anchored
   to its icon; the content swaps to Channel Outputs with a back arrow, like
   the Control Center modules. The panel height changes between views.
2. **Separate centered settings panel.** More room later, but a second
   surface to keep consistent and the quick menu closes to open it.
3. **Noctalia settings window via `openSettings`.** Ruled out: plugins only
   read config, and channel destinations are live state.

## Sketch

```
Sound                         Voice
( ) =========------  52%      [ (mic) ] Push to Talk
OUTPUT                                  Hold Alt F1 to talk
 (o) Fuxi-H3              ✓   MODE
 ( ) A35 Speaker               Push to Talk        Alt F1  ✓
 ( ) Monitor (HDMI)            Open Mic
Game   ==========-----        Switch mode           Alt F3
       Overwatch              Mute                  Alt F2  [ ]
Chat   =============--        INPUT
       Discord                 (o) Fuxi-H3                  ✓
Media  ========-------         ( ) Webcam
       Spotifast · Jellyfin   (mic) In use by Discord, Overwatch
System =============--
       Zen
Channel Outputs           >
```

## Left to the builder

- Exact sizes, spacing and glyph names, within Noctalia's own look.
- How app display names and icons are resolved (`noctalia.appIconPath`,
  desktop entries, `application.name`).
- Which device glyph each device type gets.
- Whether the state block's ring uses `ui.ring` over a glyph or a box.
