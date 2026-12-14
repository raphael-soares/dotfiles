--!nonstrict
local request = require("./lib/request.luau")

local function render(mic)
  if type(mic) ~= "table" then
    return
  end
  local glyph = ui.glyph({ name = mic.open and "microphone" or "microphone-off",
    color = mic.tone == "live" and "error" or (mic.tone == "muted" and "on_surface_variant" or nil) })
  local label
  if mic.returnLive then
    label = ui.row({ gap = 0, align = "center" }, {
      ui.label({ text = "Muted · ", color = "on_surface_variant" }),
      ui.label({ text = "Open", color = "error" }),
    })
  else
    label = ui.label({ text = mic.text, fontWeight = mic.text == "LIVE" and "bold" or nil,
      color = mic.text == "LIVE" and "on_error" or (mic.tone == "live" and "error"
        or (mic.tone == "muted" and "on_surface_variant" or nil)) })
  end
  barWidget.setGlyph(mic.open and "microphone" or "microphone-off")
  barWidget.setGlyphColor(color, "script")
  barWidget.setTooltip("Mic: " .. mic.text)
end

render(noctalia.state.get("mic"))
noctalia.state.watch("mic", render)

function onRightClick()
  request("mute")
end

-- Scroll over the voice widget does nothing; defining it keeps the wheel from reaching the bar.
function onScroll() end
