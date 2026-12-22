--!nonstrict
barWidget.setGlyph("microphone")

local function render(t)
  local status = type(t) == "table" and t.status
  barWidget.setTooltip(status and "Microphone: noise removal " .. status or "Microphone")
end

render(noctalia.state.get("treatment"))
noctalia.state.watch("treatment", render)

-- Scroll over the voice widget does nothing; defining it keeps the wheel from reaching the bar.
function onScroll() end
