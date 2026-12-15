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

local function outputKind(audio)
  for _, s in ipairs(audio.sinks) do
    if s.name == audio.defaultSink then
      return s.kind
    end
  end
  return "speakers"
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

local function appLines(audio, apps)
  local out = {}
  if #apps == 0 then
    return out
  end
  local chips = { ui.box({ width = 58, height = 1 }) }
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

local function quick(audio)
  local master = audio.master
  local list = {
    ui.row({ key = "master", gap = 8, align = "center" }, {
      ui.button({ glyph = master.muted and "volume-off" or rows.deviceGlyph(outputKind(audio)), variant = "ghost",
        tooltip = master.muted and "Unmute" or "Mute", onClick = function() request("master-mute") end }),
      ui.slider({ min = 0, max = 1.5, step = 0.01, value = master.volume, flexGrow = 1,
        onChange = function(v) request("master-volume", percent(tonumber(v))) end }),
      ui.label({ text = percent(master.volume), color = "on_surface_variant", width = 40, textAlign = "end" }),
    }),
    rows.caption("Output"),
  }
  for _, s in ipairs(pw.sinkChoices(audio)) do
    table.insert(list, rows.device({ key = "out:" .. s.name, glyph = rows.deviceGlyph(s.kind), label = s.description,
      selected = s.name == audio.defaultSink, onClick = function() request("output", s.name) end }))
  end
  table.insert(list, ui.separator({}))
  local grouped = pw.groupApps(audio)
  for _, g in ipairs(grouped.groups) do
    local c = g.channel
    table.insert(list, ui.row({ key = c.name, gap = 8, align = "center" }, {
      ui.row({ width = 56, minWidth = 56 }, { ui.label({ text = c.label }) }),
      ui.slider({ min = 0, max = 1.5, step = 0.01, value = c.volume, flexGrow = 1, controlSize = "sm",
        onChange = function(v) request("channel-volume", c.name, v) end }),
    }))
    for _, line in ipairs(appLines(audio, g.apps)) do
      table.insert(list, line)
    end
  end
  if #grouped.other > 0 then
    table.insert(list, rows.caption("Other"))
    for _, line in ipairs(appLines(audio, grouped.other)) do
      table.insert(list, line)
    end
  end
  table.insert(list, ui.separator({}))
  table.insert(list, rows.action({ key = "to-outputs", label = "Channel Outputs",
    trailing = ui.glyph({ name = "chevron-right", size = 16, color = "on_surface_variant" }),
    onClick = function()
      view = "outputs"
      render()
    end }))
  return list
end

local function outputs(audio)
  local list = {
    ui.row({ key = "back", gap = 8, align = "center", onClick = function()
      view = "quick"
      render()
    end }, {
      ui.glyph({ name = "chevron-left", size = 18 }),
      ui.label({ text = "Channel Outputs", fontWeight = "bold", fontSize = 14 }),
    }),
  }
  local sinks = pw.sinkChoices(audio)
  for _, c in ipairs(audio.channels) do
    table.insert(list, ui.separator({}))
    table.insert(list, rows.caption(c.label))
    table.insert(list, rows.device({ key = c.name .. ":output", glyph = "arrow-forward-up", label = "Follow Output",
      selected = c.target == "output", onClick = function() request("channel", c.name, "output") end }))
    for _, s in ipairs(sinks) do
      table.insert(list, rows.device({ key = c.name .. ":" .. s.name, glyph = rows.deviceGlyph(s.kind),
        label = s.description, selected = c.target == s.name,
        onClick = function() request("channel", c.name, s.name) end }))
    end
  end
  return list
end

render = function()
  local audio = noctalia.state.get("audio")
  if type(audio) ~= "table" then
    panel.render(ui.label({ text = "Loading audio devices", color = "on_surface_variant" }))
    return
  end
  panel.render(ui.scroll({ gap = 8, padding = 4, flexGrow = 1 }, view == "outputs" and outputs(audio) or quick(audio)))
end

noctalia.state.watch("audio", function()
  render()
end)

function onOpen()
  view = "quick"
  movingApp = nil
  render()
end
