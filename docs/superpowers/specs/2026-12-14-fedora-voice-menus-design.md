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

- Sound menu: master volume, output list and the four channel volumes; which
  app plays in which channel, and where each channel plays, one step away.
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
| The quick menu shows each channel as name, percent and slider only; app lists stay off it | The owner asked for a clean main screen |
| A button in the Channels card header opens a Routing view with a back arrow: an Apps card (every app by display name and icon, a select with its channel) and a Channel Outputs card (each channel with a select: Follow Output or a device) | The owner asked for one select per app; routing changes rarely, so a dropdown is fine there |
| An app outside every channel shows an empty select ("Not in a channel"), and the Channels card says how many there are | It must be visible without listing apps on the main screen |
| An app that plays into a filter (a sink and an output stream sharing `node.group`, such as Spotifast) takes the filter's channel, moving it moves the filter's output, and the filter's output is not listed as an app | Moving the app itself would bypass the processing |
| Volume sliders go from 0 to 100%; a louder value set elsewhere still shows its real percent until dragged | The owner wants 0 to 100 |
| Shortcuts sit in muted text next to what they do (Push to Talk `Alt F1`, `Alt F3` on the Mode card, `Alt F2` on the mute button's tooltip); the key-hint footer goes | macOS menu convention |
| Voice opens with a state block: mic glyph in a circle colored by state, mode as title, one hint line ("Hold Alt F1 to talk"); the mic level is a thin ring around the circle | State as an object, not a sentence |
| "In use by Discord, Overwatch" appears only when something records the mic, with a small mic glyph; hidden otherwise | Apple hides the line when nobody listens |
| Visuals follow Noctalia's own panels (control center Audio, Bluetooth): primary panel title, bordered cards with a bold title and subtitle, list items on a raised fill | The owner wants the macOS flow with Noctalia's look |
| The fullscreen overlay becomes a small capsule with a mic glyph, red while the mic is open, gone when closed | Red dot reads as screen recording |
| Bar widget click actions move from `home/noctalia/machine.toml` to the plugin manifest's `[widget.actions]` | Their proper home; panels still open next to the icon |

## Approaches considered

1. **Drill-down inside the Sound panel (picked).** One panel, still anchored
   to its icon; the content swaps to another view with a back arrow, like
   the Control Center modules. The panel height changes between views.
   The drilled-in view is Routing.
2. **Separate centered settings panel.** More room later, but a second
   surface to keep consistent and the quick menu closes to open it.
3. **Noctalia settings window via `openSettings`.** Ruled out: plugins only
   read config, and channel destinations are live state.

## Sketch

```
Sound                         Voice
Output              (spk)     [ (mic) Push to Talk      (mute) ]
 ==========-------    52%     [       Hold Alt F1 to talk      ]
 (o) Fuxi-H3              ✓   Mode                       Alt F3
 ( ) Monitor (HDMI)            Push to Talk        Alt F1  ✓
Channels          (route)      Open Mic
 Game                 80%     Input
 ==========-------             (o) Fuxi-H3                  ✓
 Chat ...                     (mic) In use by Discord, Overwatch

< Sound  (Routing)
Apps                          Channel Outputs
 Discord        [Chat    v]    Game        [Follow Output v]
 Spotify        [Media   v]    Chat        [Fuxi-H3       v]
 Zen            [System  v]    ...
```

## Left to the builder

- Exact sizes, spacing and glyph names, within Noctalia's own look.
- How app display names and icons are resolved (`noctalia.appIconPath`,
  desktop entries, `application.name`).
- Which device glyph each device type gets.
- Whether the state block's ring uses `ui.ring` over a glyph or a box.
