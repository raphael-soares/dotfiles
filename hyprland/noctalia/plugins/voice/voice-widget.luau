--!nonstrict
local request = require("./lib/request.luau")

local function render(mic)
  if type(mic) ~= "table" then
    return
  end
  local color = "on_surface"
  if mic.tone == "live" then
    color = "error"
  end
  barWidget.setGlyph(mic.open and "microphone" or "microphone-off")
  barWidget.setGlyphColor(color, "script")
  barWidget.setTooltip("Microphone: " .. mic.text)
end

render(noctalia.state.get("mic"))
noctalia.state.watch("mic", render)

function onRightClick()
  request("mode")
end

-- Scroll over the voice widget does nothing; defining it keeps the wheel from reaching the bar.
function onScroll() end
