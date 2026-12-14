--!nonstrict
local request = require("./lib/request.luau")

local glyphs = { headphones = "headphones", speakers = "speakerphone", bluetooth = "bluetooth", monitor = "device-desktop" }

local function render(audio)
  if type(audio) ~= "table" then
    return
  end
  local kind = "speakers"
  for _, s in ipairs(audio.sinks or {}) do
    if s.name == audio.defaultSink then
      kind = s.kind
    end
  end
  local muted = audio.master and audio.master.muted
  barWidget.setGlyph(muted and "volume-off" or glyphs[kind] or "volume")
  barWidget.setText(string.format("%d%%", math.floor((audio.master and audio.master.volume or 0) * 100 + 0.5)))
  local tone = muted and "on_surface_variant" or "on_surface"
  barWidget.setColor(tone, "script")
  barWidget.setGlyphColor(tone, "script")
end

render(noctalia.state.get("audio"))
noctalia.state.watch("audio", render)

function onClick()
  noctalia.togglePanel("raphael/voice:sound-panel")
end

function onRightClick()
  request("master-mute")
end

function onScroll(axis, steps)
  if axis == "vertical" then
    request("master-volume", (steps < 0 and "+" or "-") .. tostring(5 * math.abs(steps)) .. "%")
  end
end
