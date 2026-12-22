--!nonstrict
local spectrum = require("./lib/spectrum.luau")
local layout = require("./lib/layout.luau")
local request = require("./lib/request.luau")
local sections = require("./lib/sections.luau")

local render
local bars = spectrum.new("voice-spectrum", function() render() end)

local function spectrumCard()
  local list = {}
  for i, v in ipairs(bars.bars) do
    table.insert(list, ui.box({ key = tostring(i), width = 8, height = math.max(3, math.floor(v * 90)), radius = 3,
      fill = "primary" }))
  end
  return layout.card("monitor", {
    ui.row({ gap = 3, align = "end", justify = "center", height = 90 }, list),
  })
end

render = function()
  local audio = noctalia.state.get("audio")
  if type(audio) ~= "table" then
    panel.render(ui.label({ text = "Loading", color = "on_surface_variant" }))
    return
  end
  local extras = noctalia.state.get("extras") or {}
  panel.render(ui.column({ gap = 12, padding = 4 }, {
    layout.header("Microphone", sections.mixerButton()),
    spectrumCard(),
    sections.input(audio, noctalia.state.get("input"), {
      sections.switchRow("hear", "Hear Myself", extras.hear == true, "hear"),
    }),
    sections.listeners(audio),
  }))
end

for _, key in ipairs({ "audio", "extras", "treatment" }) do
  noctalia.state.watch(key, function() render() end)
end

noctalia.state.watch("input", function(source)
  bars.restart(source)
  render()
end)

function onOpen()
  bars.start(noctalia.state.get("input"))
  render()
end

-- Hearing yourself is only for a quick check, so it never outlives the panel.
function onClose()
  bars.stop()
  request("hear", "off")
end
