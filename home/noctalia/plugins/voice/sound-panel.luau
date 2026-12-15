--!nonstrict
local pw = require("./lib/pw.luau")
local rows = require("./lib/rows.luau")
local request = require("./lib/request.luau")

local view = "quick"
local movingApp = nil
local render

local function percent(v)
  return string.format("%d%%", math.floor(v * 100 + 0.5))
end

local function appButton(app)
  local icon = noctalia.appIconPath(app.icon or app.key, 16)
  local children = {}
  if icon then
    table.insert(children, ui.image({ path = icon, width = 16, height = 16 }))
  end
  table.insert(children, ui.label({ text = app.label, fontSize = 12, maxLines = 1,
    color = movingApp == app.key and "on_surface" or "on_surface_variant" }))
  return ui.row({ key = "app:" .. app.key, gap = 4, align = "center", justify = "start", flexGrow = 0, paddingH = 6, paddingV = 2, radius = 8,
    fill = movingApp == app.key and "surface_container_high" or nil,
    onClick = function()
      movingApp = movingApp ~= app.key and app.key or nil
      render()
    end }, children)
end

local function mover(audio, app)
  local options, selected = {}, -1
  for i, c in ipairs(audio.channels) do
    table.insert(options, { label = c.label, value = c.name })
    if c.name == app.channel then
      selected = i - 1
    end
  end
  return ui.segmented({ key = "move:" .. app.key, options = options, selectedIndex = selected,
    onChange = function(_, value)
      movingApp = nil
      request("app", app.key, value)
    end })
end

local function appLine(audio, apps)
  local out = {}
  if #apps == 0 then
    return out
  end
  local chips = {}
  for _, app in ipairs(apps) do
    table.insert(chips, appButton(app))
  end
  table.insert(chips, ui.spacer({ flexGrow = 1 }))
  table.insert(out, ui.row({ gap = 2, align = "center", justify = "start" }, chips))
  for _, app in ipairs(apps) do
    if app.key == movingApp then
      table.insert(out, mover(audio, app))
    end
  end
  return out
end

local function volumeRow(key, volume, onChange, button)
  local children = {
    ui.slider({ min = 0, max = 1.5, step = 0.01, value = volume, flexGrow = 1, onChange = onChange }),
    ui.label({ text = percent(volume), fontWeight = "bold", width = 44, textAlign = "end" }),
  }
  if button then
    table.insert(children, button)
  end
  return ui.row({ key = key, gap = 8, align = "center" }, children)
end

local function outputName(audio)
  for _, s in ipairs(audio.sinks) do
    if s.name == audio.defaultSink then
      return s.description
    end
  end
  return nil
end

local function quick(audio)
  local master = audio.master
  local outputRows = {
    volumeRow("master", master.volume, function(v) request("master-volume", percent(tonumber(v))) end,
      ui.button({ glyph = master.muted and "volume-off" or "volume", variant = "ghost", controlSize = "sm",
        tooltip = master.muted and "Unmute" or "Mute", onClick = function() request("master-mute") end })),
  }
  for _, s in ipairs(pw.sinkChoices(audio)) do
    table.insert(outputRows, rows.device({ key = "out:" .. s.name, glyph = rows.deviceGlyph(s.kind),
      label = s.description, selected = s.name == audio.defaultSink,
      onClick = function() request("output", s.name) end }))
  end

  local channelRows = {}
  local grouped = pw.groupApps(audio)
  for _, g in ipairs(grouped.groups) do
    local c = g.channel
    local inner = {
      ui.label({ text = c.label, fontWeight = "bold" }),
      volumeRow(c.name, c.volume, function(v) request("channel-volume", c.name, v) end),
    }
    for _, line in ipairs(appLine(audio, g.apps)) do
      table.insert(inner, line)
    end
    table.insert(channelRows, ui.column({ key = c.name, gap = 4, paddingH = 10, paddingV = 8, radius = 10,
      fill = "surface_container_high" }, inner))
  end
  if #grouped.other > 0 then
    local inner = { ui.label({ text = "Other", fontWeight = "bold" }) }
    for _, line in ipairs(appLine(audio, grouped.other)) do
      table.insert(inner, line)
    end
    table.insert(channelRows, ui.column({ key = "other", gap = 4, paddingH = 10, paddingV = 8, radius = 10,
      fill = "surface_container_high" }, inner))
  end
  table.insert(channelRows, rows.action({ key = "to-outputs", label = "Channel Outputs",
    trailing = ui.glyph({ name = "chevron-right", size = 16, color = "on_surface_variant" }),
    onClick = function()
      view = "outputs"
      render()
    end }))

  return {
    rows.panelTitle("Sound"),
    rows.card({ key = "output", title = "Output", subtitle = outputName(audio) }, outputRows),
    rows.card({ key = "channels", title = "Channels" }, channelRows),
  }
end

local function outputs(audio)
  local list = {
    ui.row({ key = "back", gap = 6, align = "center", onClick = function()
      view = "quick"
      render()
    end }, {
      ui.glyph({ name = "chevron-left", size = 18, color = "primary" }),
      rows.panelTitle("Channel Outputs"),
    }),
  }
  local sinks = pw.sinkChoices(audio)
  for _, c in ipairs(audio.channels) do
    local choices = {
      rows.device({ key = c.name .. ":output", glyph = "arrow-forward-up", label = "Follow Output",
        selected = c.target == "output", onClick = function() request("channel", c.name, "output") end }),
    }
    for _, s in ipairs(sinks) do
      table.insert(choices, rows.device({ key = c.name .. ":" .. s.name, glyph = rows.deviceGlyph(s.kind),
        label = s.description, selected = c.target == s.name,
        onClick = function() request("channel", c.name, s.name) end }))
    end
    table.insert(list, rows.card({ key = "card:" .. c.name, title = c.label }, choices))
  end
  return list
end

render = function()
  local audio = noctalia.state.get("audio")
  if type(audio) ~= "table" then
    panel.render(ui.label({ text = "Loading audio devices", color = "on_surface_variant" }))
    return
  end
  panel.render(ui.scroll({ gap = 10, padding = 4, flexGrow = 1 }, view == "outputs" and outputs(audio) or quick(audio)))
end

noctalia.state.watch("audio", function()
  render()
end)

function onOpen()
  view = "quick"
  movingApp = nil
  render()
end
