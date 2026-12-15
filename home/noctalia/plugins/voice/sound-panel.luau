--!nonstrict
local rows = require("./lib/rows.luau")
local request = require("./lib/request.luau")
local sections = require("./lib/sections.luau")

local function render()
  local audio = noctalia.state.get("audio")
  if type(audio) ~= "table" then
    panel.render(ui.label({ text = "Loading audio devices", color = "on_surface_variant" }))
    return
  end
  panel.render(ui.column({ gap = 12, padding = 4 }, {
    ui.row({ key = "head", align = "center" }, {
      ui.column({ flexGrow = 1 }, { rows.panelTitle("Sound") }), sections.mixerButton() }),
    sections.output(audio),
    rows.section({ key = "channels", title = "Channels" }, (function()
      local list = {}
      for _, c in ipairs(audio.channels) do
        table.insert(list, rows.volume({ key = c.name, glyph = rows.channelGlyph(c.name), tooltip = c.label,
          value = c.volume, onChange = function(v) request("channel-volume", c.name, string.format("%.2f", v)) end }))
      end
      return list
    end)()),
  }))
end

noctalia.state.watch("audio", function()
  render()
end)

function onOpen()
  render()
end
