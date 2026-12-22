--!nonstrict
local layout = require("./lib/layout.luau")
local sections = require("./lib/sections.luau")

local function render()
  local audio = noctalia.state.get("audio")
  if type(audio) ~= "table" then
    panel.render(ui.label({ text = "Loading", color = "on_surface_variant" }))
    return
  end
  panel.render(ui.column({ gap = 12, padding = 4 }, {
    layout.header("Voice", sections.mixerButton()),
    sections.input(audio, noctalia.state.get("input")),
    sections.listeners(audio),
  }))
end

noctalia.state.watch("audio", function() render() end)
noctalia.state.watch("input", function() render() end)

function onOpen()
  render()
end
