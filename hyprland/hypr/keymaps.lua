local programs = require("variables")
local mainMod = "SUPER" -- Sets "Windows" key as main modifier
local ipc = "noctalia msg "

local directions = {
  LEFT = "H",
  DOWN = "J",
  UP = "K",
  RIGHT = "L",
}

hl.bind(mainMod .. " + Return", hl.dsp.exec_cmd(programs.terminal))
hl.bind(mainMod .. " + Q", hl.dsp.window.close())
hl.bind(mainMod .. " + Escape", hl.dsp.exec_cmd(ipc .. "session lock"))
hl.bind(mainMod .. " + M", hl.dsp.window.fullscreen({ mode = "fullscreen" }))
hl.bind(mainMod .. " + F", function()
  hl.dispatch(hl.dsp.window.float({ action = "toggle" }))
  local win = hl.get_active_window()
  local mon = hl.get_active_monitor()
  if not (win and win.floating and mon) then
    return
  end
  hl.dispatch(hl.dsp.window.resize({
    x = math.floor(mon.width / mon.scale * 0.6),
    y = math.floor(mon.height / mon.scale * 0.6),
  }))
  hl.dispatch(hl.dsp.window.center())
end)

-- Move focus with mainMod + arrow keys
hl.bind(mainMod .. "+" .. directions.LEFT, hl.dsp.focus({ direction = "left" }))
hl.bind(mainMod .. "+" .. directions.DOWN, hl.dsp.focus({ direction = "down" }))
hl.bind(mainMod .. "+" .. directions.RIGHT, hl.dsp.focus({ direction = "right" }))
hl.bind(mainMod .. "+" .. directions.UP, hl.dsp.focus({ direction = "up" }))

hl.bind(mainMod .. " + SHIFT +" .. directions.LEFT, hl.dsp.window.move({ direction = "left" }))
hl.bind(mainMod .. " + SHIFT +" .. directions.DOWN, hl.dsp.window.move({ direction = "down" }))
hl.bind(mainMod .. " + SHIFT +" .. directions.RIGHT, hl.dsp.window.move({ direction = "right" }))
hl.bind(mainMod .. " + SHIFT +" .. directions.UP, hl.dsp.window.move({ direction = "up" }))

hl.bind(
  mainMod .. " + CTRL +" .. directions.LEFT,
  hl.dsp.window.resize({ x = -40, y = 0, relative = true }),
  { repeating = true }
)
hl.bind(
  mainMod .. " + CTRL +" .. directions.DOWN,
  hl.dsp.window.resize({ x = 0, y = 40, relative = true }),
  { repeating = true }
)
hl.bind(
  mainMod .. " + CTRL +" .. directions.RIGHT,
  hl.dsp.window.resize({ x = 40, y = 0, relative = true }),
  { repeating = true }
)
hl.bind(
  mainMod .. " + CTRL +" .. directions.UP,
  hl.dsp.window.resize({ x = 0, y = -40, relative = true }),
  { repeating = true }
)

-- Switch workspaces with mainMod + [0-9]
-- Move active window to a workspace with mainMod + SHIFT + [0-9]
for i = 1, 10 do
  local key = i % 10 -- 10 maps to key 0
  hl.bind(mainMod .. " + " .. key, hl.dsp.focus({ workspace = i }))
  hl.bind(mainMod .. " + SHIFT + " .. key, hl.dsp.window.move({ workspace = i }))
end

-- Example special workspace (scratchpad)
hl.bind(mainMod .. " + S", hl.dsp.workspace.toggle_special("magic"))
hl.bind(mainMod .. " + SHIFT + S", hl.dsp.window.move({ workspace = "special:magic" }))

-- Scroll through existing workspaces with mainMod + scroll
hl.bind(mainMod .. " + mouse_down", hl.dsp.focus({ workspace = "e+1" }))
hl.bind(mainMod .. " + mouse_up", hl.dsp.focus({ workspace = "e-1" }))

-- Move/resize windows with mainMod + LMB/RMB and dragging
hl.bind(mainMod .. " + mouse:272", hl.dsp.window.drag(), { mouse = true })
hl.bind(mainMod .. " + mouse:273", hl.dsp.window.resize(), { mouse = true })
-- Moonlight sends the right button as an instant click, never held: resize over
-- the stream needs a left-button bind.
hl.bind(mainMod .. " + SHIFT + mouse:272", hl.dsp.window.resize(), { mouse = true })

-- Core binds
hl.bind(mainMod .. "+D", hl.dsp.exec_cmd(ipc .. "panel-toggle launcher"))
hl.bind(mainMod .. "+C", hl.dsp.exec_cmd(ipc .. "panel-toggle control-center"))
hl.bind(mainMod .. "+comma", hl.dsp.exec_cmd(ipc .. "settings-toggle"))

-- Media keys
require("volume_keys")()
hl.bind("XF86MonBrightnessUp", hl.dsp.exec_cmd(ipc .. "brightness-up"))
hl.bind("XF86MonBrightnessDown", hl.dsp.exec_cmd(ipc .. "brightness-down"))

-- SUPER+O opens the picker (raphael/hypr-displays plugin).
hl.bind(
  mainMod .. " + O",
  hl.dsp.exec_cmd(
    "noctalia msg plugin raphael/hypr-displays:modes all next; noctalia msg panel-open raphael/hypr-displays:modes"
  )
)

-- bin/screenshot: Print selects an area of the frozen monitor; ALT+Print starts with the
-- focused window selected.
hl.bind("Print", hl.dsp.exec_cmd("screenshot"))
hl.bind("ALT + Print", hl.dsp.exec_cmd("screenshot window"))

-- SUPER+P prints the focused monitor straight to ~/Pictures/Screenshots, also inside games.
hl.bind(
  mainMod .. " + P",
  hl.dsp.exec_cmd(
    [[sh -c 'f=~/Pictures/Screenshots/Screenshot_$(date +%Y%m%d_%H%M%S).png; grim -o "$(hyprctl monitors -j | jq -r ".[] | select(.focused).name")" "$f" && notify-send "Screenshot" "$f"']]
  ),
  { dont_inhibit = true }
)
hl.bind(mainMod .. " + SHIFT + P", hl.dsp.exec_cmd("screenshot"))

local voice = "noctalia msg plugin raphael/voice:core all "
hl.bind("ALT + F1", hl.dsp.exec_cmd(voice .. "talk-press"), { non_consuming = true })
hl.bind("ALT + F1", hl.dsp.exec_cmd(voice .. "talk-release"), { release = true, non_consuming = true })
-- ALT can come up before F1; releasing it must also close the mic.
hl.bind("ALT + Alt_L", hl.dsp.exec_cmd(voice .. "talk-release"), { release = true, non_consuming = true })
hl.bind("ALT + F3", hl.dsp.exec_cmd(voice .. "mode"))
