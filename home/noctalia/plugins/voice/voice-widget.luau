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
  if mic.text == "LIVE" then
    glyph = ui.glyph({ name = "microphone", color = "on_error" })
  end
  barWidget.render(ui.row({ gap = 6, align = "center", paddingH = mic.text == "LIVE" and 8 or 0, radius = 8,
    fill = mic.text == "LIVE" and "error" or nil }, { glyph, label }))
end

render(noctalia.state.get("mic"))
noctalia.state.watch("mic", render)

function onClick()
  noctalia.togglePanel("raphael/voice:voice-panel")
end

function onRightClick()
  request("mute")
end

-- Scroll over the voice widget does nothing; defining it keeps the wheel from reaching the bar.
function onScroll() end
