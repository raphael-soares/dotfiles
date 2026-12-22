--!nonstrict
barWidget.setGlyph("microphone")
barWidget.setTooltip("Microphone")

-- Scroll over the voice widget does nothing; defining it keeps the wheel from reaching the bar.
function onScroll() end
