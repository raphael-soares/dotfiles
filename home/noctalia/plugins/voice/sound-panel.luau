--!nonstrict
local pw = require("./lib/pw.luau")
local rows = require("./lib/rows.luau")
local request = require("./lib/request.luau")

local view = "quick"
local render

local channelGlyphs = {
  ["voice.game"] = "device-gamepad-2",
  ["voice.chat"] = "messages",
  ["voice.media"] = "music",
  ["voice.system"] = "device-desktop",
}

local function go(next)
  view = next
  render()
end

local function channelItem(c)
  return rows.volume({ key = c.name, glyph = channelGlyphs[c.name] or "volume", tooltip = c.label, value = c.volume,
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
  local loose = #pw.groupApps(audio).other
  local routeButton = ui.button({ glyph = "route", controlSize = "sm", variant = loose > 0 and "secondary" or "ghost",
    tooltip = "Apps and outputs", onClick = function() go("routing") end })

  return rows.page(rows.panelTitle("Sound"), {
    rows.section({ key = "output", title = "Output", trailing = muteButton }, outputRows),
    rows.section({ key = "channels", title = "Channels", trailing = routeButton,
      subtitle = loose > 0 and string.format("%d %s not in a channel", loose, loose == 1 and "app" or "apps") or nil },
      channelRows),
  })
end

local function appIcon(app)
  local icon = noctalia.appIconPath(app.icon or app.key, 16)
  if icon then
    return ui.image({ path = icon, width = 16, height = 16 })
  end
  return ui.glyph({ name = "app-window", size = 16, color = "on_surface_variant" })
end

local function choiceRow(key, leading, label, options, selected, placeholder, onPick)
  return rows.item({ key = key }, {
    leading,
    ui.label({ text = label, flexGrow = 1, maxLines = 1 }),
    ui.select({ options = options, selectedIndex = selected, placeholder = placeholder, controlSize = "sm",
      width = 160, onChange = function(index) onPick(tonumber(index) + 1) end }),
  })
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
    table.insert(appRows, choiceRow("app:" .. app.key, appIcon(app), app.label, channelLabels,
      selected and selected - 1 or nil, "Not in a channel",
      function(i) request("app", app.key, channelNames[i]) end))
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
    table.insert(outputRows, choiceRow("target:" .. c.name, ui.glyph({ name = "volume", size = 16,
      color = "on_surface_variant" }), c.label, targetLabels, selected and selected - 1 or nil, "Unplugged",
      function(i) request("channel", c.name, targets[i]) end))
  end

  local back = ui.row({ key = "back", gap = 6, align = "center", onClick = function() go("quick") end }, {
    ui.glyph({ name = "chevron-left", size = 18, color = "primary" }),
    rows.panelTitle("Sound"),
  })
  return rows.page(back, {
    rows.section({ key = "apps", title = "Apps", subtitle = "Which channel each app plays in" }, appRows),
    rows.section({ key = "targets", title = "Channel Outputs", subtitle = "Where each channel plays" }, outputRows),
  })
end

render = function()
  local audio = noctalia.state.get("audio")
  if type(audio) ~= "table" then
    panel.render(ui.label({ text = "Loading audio devices", color = "on_surface_variant" }))
    return
  end
  panel.render(ui.scroll({ gap = 12, padding = 4, flexGrow = 1 }, view == "routing" and routing(audio) or quick(audio)))
end

noctalia.state.watch("audio", function()
  render()
end)

function onOpen()
  view = "quick"
  render()
end
