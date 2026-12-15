--!nonstrict
local pw = require("./lib/pw.luau")
local spectrum = require("./lib/spectrum.luau")
local layout = require("./lib/layout.luau")
local rows = require("./lib/rows.luau")
local request = require("./lib/request.luau")
local sections = require("./lib/sections.luau")

local pages = {
  { id = "sound", label = "Sound", glyph = "volume" },
  { id = "apps", label = "Apps", glyph = "apps" },
  { id = "microphone", label = "Microphone", glyph = "microphone" },
}

local page = "sound"
local render
local show
local bars = spectrum.new("voice-mixer-spectrum", function()
  if page == "microphone" then
    render()
  end
end)

local function monitorCard(open)
  local list = {}
  for i, v in ipairs(bars.bars) do
    table.insert(list, ui.box({ key = tostring(i), width = 12, height = math.max(3, math.floor(v * 110)), radius = 3,
      fill = open and "error" or "primary" }))
  end
  return layout.card("monitor", {
    ui.row({ gap = 4, align = "end", justify = "center", height = 110 }, list),
  })
end

local function appIcon(app)
  local icon = noctalia.appIconPath(app.icon or app.key, 18)
  if icon then
    return ui.image({ path = icon, width = 18, height = 18 })
  end
  return ui.glyph({ name = "app-window", size = 18, color = "on_surface_variant" })
end

-- The spectrum only runs on the Microphone page, the one place that shows it.
show = function(id)
  page = id
  if id == "microphone" then
    bars.start(noctalia.state.get("input"))
  else
    bars.stop()
  end
  render()
end

local function sidebar()
  local items = {}
  for _, p in ipairs(pages) do
    local on = p.id == page
    table.insert(items, ui.row({ key = p.id, gap = 10, align = "center", padding = 8, radius = 8,
      fill = on and "primary" or nil, onClick = function() show(p.id) end }, {
      ui.glyph({ name = p.glyph, size = 18, color = on and "on_primary" or "on_surface" }),
      ui.label({ text = p.label, fontWeight = "bold", color = on and "on_primary" or "on_surface" }),
    }))
  end
  return ui.column({ key = "sidebar", width = 170, gap = 4, padding = 8, radius = 12, fill = "surface_container",
    border = "outline_variant", borderWidth = 1 }, items)
end

-- One row per channel: name, volume, mute and where it plays, so no channel needs a page of its own.
local function channelsSection(audio)
  local targets, labels = { "output" }, { "Follow Output" }
  for _, s in ipairs(pw.sinkChoices(audio)) do
    table.insert(targets, s.name)
    table.insert(labels, s.description)
  end
  local list = {}
  for _, c in ipairs(audio.channels) do
    local selected = table.find(targets, c.target)
    table.insert(list, ui.row({ key = c.name, gap = 8, align = "center" }, {
      ui.column({ flexGrow = 1 }, {
        rows.volume({ key = "fader", value = c.volume,
          icon = ui.row({ gap = 8, align = "center", width = 84 }, {
            ui.glyph({ name = rows.channelGlyph(c.name), size = 18, color = "on_surface_variant" }),
            ui.label({ text = c.label }) }),
          onChange = function(v) request("channel-volume", c.name, string.format("%.2f", v)) end }),
      }),
      ui.button({ glyph = c.muted and "volume-off" or "volume", controlSize = "sm",
        variant = c.muted and "destructive" or "ghost", tooltip = c.muted and "Unmute" or "Mute",
        onClick = function() request("channel-mute", c.name) end }),
      ui.select({ options = labels, selectedIndex = selected and selected - 1 or nil,
        placeholder = "Unplugged, using Output", controlSize = "sm", width = 200,
        onChange = function(i) request("channel", c.name, targets[tonumber(i) + 1]) end }),
    }))
  end
  return layout.section({ key = "channels", title = "Channels" }, list)
end

-- Apps get no volume of their own: the channel is the only volume, so there are never two layers to fight.
local function appsSection(audio)
  local names, labels = {}, {}
  for i, c in ipairs(audio.channels) do
    names[i] = c.name
    labels[i] = c.label
  end
  local apps = table.clone(audio.apps)
  table.sort(apps, function(a, b) return a.label < b.label end)
  local list = {}
  for _, app in ipairs(apps) do
    local selected = table.find(names, app.channel)
    table.insert(list, layout.item({ key = "app:" .. app.key }, {
      appIcon(app),
      ui.label({ text = app.label, flexGrow = 1, maxLines = 1 }),
      ui.select({ options = labels, selectedIndex = selected and selected - 1 or nil, placeholder = "Not in a channel",
        controlSize = "sm", width = 160, onChange = function(i) request("app", app.key, names[tonumber(i) + 1]) end }),
    }))
  end
  if #list == 0 then
    table.insert(list, ui.label({ text = "No app is playing sound", color = "on_surface_variant", fontSize = 12 }))
  end
  return layout.section({ key = "apps", title = "Playing Now" }, { ui.scroll({ gap = 6, flexGrow = 1 }, list) })
end

local function switchRow(key, label, checked, event)
  return layout.item({ key = key }, {
    ui.label({ text = label, flexGrow = 1 }),
    ui.toggle({ checked = checked, onChange = function(v) request(event, v == "true" and "on" or "off") end }),
  })
end

local function pageBody(audio)
  if page == "apps" then
    return { appsSection(audio) }
  end
  if page == "microphone" then
    local extras = noctalia.state.get("extras") or {}
    local body = {}
    local state = noctalia.state.get("mic")
    if type(state) == "table" then
      table.insert(body, sections.voiceState(state))
      table.insert(body, monitorCard(state.open))
    end
    table.insert(body, sections.input(audio, noctalia.state.get("input"), {
      switchRow("hear", "Hear Myself", extras.hear == true, "hear"),
    }))
    local listeners = sections.listeners(audio)
    if listeners then
      table.insert(body, listeners)
    end
    return body
  end
  return { sections.output(audio), channelsSection(audio) }
end

render = function()
  local audio = noctalia.state.get("audio")
  if type(audio) ~= "table" then
    panel.render(ui.label({ text = "Loading audio devices", color = "on_surface_variant" }))
    return
  end
  local title
  for _, p in ipairs(pages) do
    if p.id == page then
      title = p.label
    end
  end
  local content = { layout.title(title) }
  for _, s in ipairs(pageBody(audio)) do
    table.insert(content, s)
  end
  panel.render(ui.row({ gap = 12, padding = 4, flexGrow = 1 }, {
    sidebar(),
    ui.column({ key = page, gap = 12, flexGrow = 1 }, content),
  }))
end

for _, key in ipairs({ "audio", "mic", "extras" }) do
  noctalia.state.watch(key, function() render() end)
end

noctalia.state.watch("input", function(source)
  if page == "microphone" then
    bars.restart(source)
  end
  render()
end)

function onOpen()
  show("sound")
end

-- Hearing yourself is only for a quick check, so it never outlives the mixer.
function onClose()
  bars.stop()
  request("hear", "off")
end
