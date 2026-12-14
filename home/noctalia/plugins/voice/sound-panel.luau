--!nonstrict
local pw = require("./lib/pw.luau")
local request = require("./lib/request.luau")

local function title(text)
  return ui.label({ text = text, fontSize = 13, fontWeight = "bold", color = "primary" })
end

local function render()
  local audio = noctalia.state.get("audio")
  if type(audio) ~= "table" then
    panel.render(ui.label({ text = "Loading audio devices" }))
    return
  end
  local sinks = pw.sinkChoices(audio)
  local names, selected = {}, 0
  for i, s in ipairs(sinks) do
    table.insert(names, s.description)
    if s.name == audio.defaultSink then
      selected = i - 1
    end
  end
  local targetNames = { "Output" }
  for _, n in ipairs(names) do
    table.insert(targetNames, n)
  end

  local rows = {
    title("Output"),
    ui.select({ key = "output", options = names, selectedIndex = selected, onChange = function(index)
      local s = sinks[tonumber(index) + 1]
      if s then request("output", s.name) end
    end }),
    ui.row({ gap = 8, align = "center" }, {
      ui.slider({ key = "master", min = 0, max = 1.5, step = 0.01, value = audio.master.volume, flexGrow = 1,
        onChange = function(v) request("master-volume", string.format("%d%%", math.floor(tonumber(v) * 100 + 0.5))) end }),
      ui.button({ glyph = audio.master.muted and "volume-off" or "volume", variant = "ghost",
        tooltip = "Mute", onClick = function() request("master-mute") end }),
    }),
    ui.separator({}),
    title("Channels"),
  }
  for _, c in ipairs(audio.channels) do
    local target = 0
    for i, s in ipairs(sinks) do
      if s.name == c.target then
        target = i
      end
    end
    table.insert(rows, ui.row({ key = c.name, gap = 8, align = "center" }, {
      ui.label({ text = c.label, width = 64 }),
      ui.slider({ min = 0, max = 1.5, step = 0.01, value = c.volume, flexGrow = 1,
        onChange = function(v) request("channel-volume", c.name, v) end }),
      ui.select({ options = targetNames, selectedIndex = target, width = 150, controlSize = "sm",
        onChange = function(index)
          local i = tonumber(index)
          request("channel", c.name, i == 0 and "output" or sinks[i].name)
        end }),
    }))
  end
  table.insert(rows, ui.separator({}))
  table.insert(rows, title("Apps"))
  local channelLabels, channelNames = {}, {}
  for _, c in ipairs(audio.channels) do
    table.insert(channelLabels, c.label)
    table.insert(channelNames, c.name)
  end
  if #audio.apps == 0 then
    table.insert(rows, ui.label({ text = "Nothing is playing", color = "on_surface_variant" }))
  end
  for _, app in ipairs(audio.apps) do
    local current = -1
    for i, name in ipairs(channelNames) do
      if name == app.channel then
        current = i - 1
      end
    end
    table.insert(rows, ui.row({ key = "app:" .. app.key, gap = 8, align = "center" }, {
      ui.label({ text = app.label, flexGrow = 1, maxLines = 1 }),
      ui.select({ options = channelLabels, selectedIndex = current, placeholder = "Other", width = 150,
        controlSize = "sm", onChange = function(index)
          request("app", app.key, channelNames[tonumber(index) + 1])
        end }),
    }))
  end
  panel.render(ui.scroll({ gap = 10, padding = 4, flexGrow = 1 }, rows))
end

noctalia.state.watch("audio", function()
  render()
end)

function onOpen()
  render()
end
