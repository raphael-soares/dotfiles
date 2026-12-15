--!nonstrict
local pw = require("./lib/pw.luau")
local rows = require("./lib/rows.luau")
local request = require("./lib/request.luau")

local function channelItem(c)
  return rows.volume({ key = c.name, glyph = rows.channelGlyph(c.name), tooltip = c.label, value = c.volume,
    onChange = function(v) request("channel-volume", c.name, v) end })
end

local function quick(audio)
  local master = audio.master
  local sinks = pw.sinkChoices(audio)
  local sinkNames, sinkLabels = {}, {}
  for i, s in ipairs(sinks) do
    sinkNames[i] = s.name
    sinkLabels[i] = s.description
  end
  local current = table.find(sinkNames, audio.defaultSink)
  local outputRows = {
    rows.volume({ key = "master", glyph = rows.deviceGlyph(current and sinks[current].kind), tooltip = "Output volume",
      value = master.volume, onChange = function(v) request("master-volume", rows.percent(v)) end }),
  }
  table.insert(outputRows, rows.picker({ key = "device", options = sinkLabels, selectedIndex = current and current - 1 or nil,
    placeholder = "No output", onChange = function(i) request("output", sinkNames[tonumber(i) + 1]) end }))
  local muteButton = ui.button({ glyph = master.muted and "volume-off" or "volume", controlSize = "sm",
    variant = master.muted and "destructive" or "ghost", tooltip = master.muted and "Unmute" or "Mute",
    onClick = function() request("master-mute") end })

  local channelRows = {}
  for _, c in ipairs(audio.channels) do
    table.insert(channelRows, channelItem(c))
  end
  return rows.page(rows.panelTitle("Sound"), {
    rows.section({ key = "output", title = "Output", trailing = muteButton }, outputRows),
    rows.section({ key = "channels", title = "Channels", trailing = ui.button({ glyph = "adjustments-horizontal",
      controlSize = "sm", variant = #pw.groupApps(audio).other > 0 and "secondary" or "ghost", tooltip = "Mixer",
      onClick = function() noctalia.togglePanel("raphael/voice:mixer-panel") end }) }, channelRows),
  })
end

local function render()
  local audio = noctalia.state.get("audio")
  if type(audio) ~= "table" then
    panel.render(ui.label({ text = "Loading audio devices", color = "on_surface_variant" }))
    return
  end
  panel.render(ui.scroll({ gap = 12, padding = 4, flexGrow = 1 }, quick(audio)))
end

noctalia.state.watch("audio", function()
  render()
end)

function onOpen()
  render()
end
