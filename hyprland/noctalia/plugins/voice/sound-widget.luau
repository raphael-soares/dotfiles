--!nonstrict
local request = require("./lib/request.luau")

local function glyphFor(volume, muted)
  if muted or volume <= 0 then
    return "volume-off"
  elseif volume < 0.34 then
    return "volume-3"
  elseif volume < 0.67 then
    return "volume-2"
  end
  return "volume"
end

local function render(audio)
  if type(audio) ~= "table" then
    return
  end
  local muted = audio.master and audio.master.muted
  local volume = audio.master and audio.master.volume or 0
  barWidget.setGlyph(glyphFor(volume, muted))
  barWidget.setTooltip(string.format("%d%%", math.floor(volume * 100 + 0.5)))
  local tone = muted and "on_surface_variant" or "on_surface"
  barWidget.setGlyphColor(tone, "script")
end

render(noctalia.state.get("audio"))
noctalia.state.watch("audio", render)

function onRightClick()
  request("master-mute")
end

function onScroll(axis, steps)
  if axis == "vertical" then
    request("master-volume", (steps < 0 and "+" or "-") .. tostring(5 * math.abs(steps)) .. "%")
  end
end
