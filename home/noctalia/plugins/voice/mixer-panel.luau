--!nonstrict
local pw = require("./lib/pw.luau")
local rows = require("./lib/rows.luau")
local request = require("./lib/request.luau")

local function appIcon(app)
  local icon = noctalia.appIconPath(app.icon or app.key, 18)
  if icon then
    return ui.image({ path = icon, width = 18, height = 18 })
  end
  return ui.glyph({ name = "app-window", size = 18, color = "on_surface_variant" })
end

local function choiceRow(key, leading, label, options, selected, placeholder, onPick)
  local children = {}
  if leading then
    table.insert(children, leading)
  end
  table.insert(children, ui.label({ text = label, flexGrow = 1, maxLines = 1 }))
  table.insert(children, ui.select({ options = options, selectedIndex = selected, placeholder = placeholder,
    controlSize = "sm", width = 160, onChange = function(index) onPick(tonumber(index) + 1) end }))
  return rows.item({ key = key }, children)
end

local function routing(audio)
  local channelNames, channelLabels = {}, {}
  for i, c in ipairs(audio.channels) do
    channelNames[i] = c.name
    channelLabels[i] = c.label
  end
  local apps = table.clone(audio.apps)
  table.sort(apps, function(a, b) return a.label < b.label end)

  local appRows = {}
  for _, app in ipairs(apps) do
    local selected = table.find(channelNames, app.channel)
    table.insert(appRows, ui.column({ key = "app:" .. app.key, gap = 2 }, {
      choiceRow("channel", nil, app.label, channelLabels, selected and selected - 1 or nil, "Not in a channel",
        function(i) request("app", app.key, channelNames[i]) end),
      rows.volume({ key = "volume", icon = appIcon(app), value = app.volume or 1,
        onChange = function(v) request("app-volume", app.key, string.format("%.2f", v)) end }),
    }))
  end
  if #appRows == 0 then
    table.insert(appRows, ui.label({ text = "No app is playing sound", color = "on_surface_variant", fontSize = 12 }))
  end

  local sinks = pw.sinkChoices(audio)
  local targets, targetLabels = { "output" }, { "Follow Output" }
  for _, s in ipairs(sinks) do
    table.insert(targets, s.name)
    table.insert(targetLabels, s.description)
  end
  local outputRows = {}
  for _, c in ipairs(audio.channels) do
    local selected = table.find(targets, c.target)
    table.insert(outputRows, choiceRow("target:" .. c.name, ui.glyph({ name = rows.channelGlyph(c.name), size = 18,
      color = "on_surface_variant" }), c.label, targetLabels, selected and selected - 1 or nil, "Unplugged",
      function(i) request("channel", c.name, targets[i]) end))
  end

  return rows.page(rows.panelTitle("Mixer"), {
    rows.section({ key = "apps", title = "Apps" }, appRows),
    rows.section({ key = "targets", title = "Channel Outputs" }, outputRows),
  })
end

local function render()
  local audio = noctalia.state.get("audio")
  if type(audio) ~= "table" then
    panel.render(ui.label({ text = "Loading audio devices", color = "on_surface_variant" }))
    return
  end
  panel.render(ui.scroll({ gap = 12, padding = 4, flexGrow = 1 }, routing(audio)))
end

noctalia.state.watch("audio", function()
  render()
end)

function onOpen()
  render()
end
