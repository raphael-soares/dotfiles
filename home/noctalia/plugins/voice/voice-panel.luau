--!nonstrict
local meter = require("./lib/meter.luau")
local rows = require("./lib/rows.luau")
local sections = require("./lib/sections.luau")

local render
local mic = meter.new("voice-meter", function() render() end)

render = function()
  local state = noctalia.state.get("mic")
  local audio = noctalia.state.get("audio")
  if type(state) ~= "table" or type(audio) ~= "table" then
    panel.render(ui.label({ text = "Loading", color = "on_surface_variant" }))
    return
  end
  panel.render(ui.column({ gap = 12, padding = 4 }, {
    ui.row({ key = "head", align = "center" }, {
      ui.column({ flexGrow = 1 }, { rows.panelTitle("Voice") }), sections.mixerButton() }),
    sections.voiceState(state, mic.level),
    sections.input(audio, noctalia.state.get("input")),
    sections.listeners(audio),
  }))
end

noctalia.state.watch("mic", function() render() end)
noctalia.state.watch("audio", function() render() end)
noctalia.state.watch("input", function() render() end)

function onOpen()
  render()
  mic.start()
end

function onClose()
  mic.stop()
end
