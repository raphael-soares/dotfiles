--!nonstrict
local spectrum = require("./lib/spectrum.luau")
local layout = require("./lib/layout.luau")
local request = require("./lib/request.luau")
local sections = require("./lib/sections.luau")

local render
local bars = spectrum.new("voice-spectrum", function() render() end)

render = function()
  local audio = noctalia.state.get("audio")
  if type(audio) ~= "table" then
    panel.render(ui.label({ text = "Loading", color = "on_surface_variant" }))
    return
  end
  local content = { layout.header("Microphone", sections.mixerButton()) }
  for _, s in ipairs(sections.microphone(audio, bars, 90)) do
    table.insert(content, s)
  end
  panel.render(ui.column({ gap = 12, padding = 4 }, content))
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
