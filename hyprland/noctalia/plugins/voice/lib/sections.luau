--!nonstrict
-- Cards shared by the Sound panel, the Voice panel and the mixer, so the three draw the same thing.
local pw = require("./pw.luau")
local rows = require("./rows.luau")
local request = require("./request.luau")

local sections = {}

function sections.mixerButton()
  return ui.button({ text = "Mixer", glyph = "adjustments-horizontal", controlSize = "sm", variant = "ghost",
    onClick = function() noctalia.togglePanel("raphael/voice:mixer-panel") end })
end

function sections.output(audio)
  local master = audio.master
  local sinks = pw.sinkChoices(audio)
  local names, labels = {}, {}
  for i, s in ipairs(sinks) do
    names[i] = s.name
    labels[i] = s.description
  end
  local current = table.find(names, audio.defaultSink)
  return rows.section({ key = "output", title = "Output",
    trailing = ui.button({ glyph = master.muted and "volume-off" or "volume", controlSize = "sm",
      variant = master.muted and "destructive" or "ghost", tooltip = master.muted and "Unmute" or "Mute",
      onClick = function() request("master-mute") end }) }, {
    rows.volume({ key = "master", glyph = rows.deviceGlyph(current and sinks[current].kind), tooltip = "Output volume",
      value = master.volume, onChange = function(v) request("master-volume", rows.percent(v)) end }),
    rows.picker({ key = "device", options = labels, selectedIndex = current and current - 1 or nil,
      placeholder = "No output", onChange = function(i) request("output", names[tonumber(i) + 1]) end }),
  })
end

local function headline(mic)
  if mic.muted then
    return "Muted", "Unmute and everyone hears you"
  end
  if mic.mode == "open" then
    return "Open Mic", "Everyone can hear you"
  end
  if mic.open then
    return "Talking", "Release Alt F1 to stop"
  end
  return "Push to Talk", "Hold Alt F1 to talk"
end

function sections.voiceState(mic, level)
  local title, hint = headline(mic)
  local color = mic.open and "error" or (mic.muted and "on_surface_variant" or "on_surface")
  return rows.card("state", { ui.row({ gap = 12, align = "center", tooltip = "Switch Push to Talk and Open Mic  Alt F3",
    onClick = function() request("mode") end }, {
    level and ui.row({ gap = 0, align = "center", width = 68 }, {
      ui.ring({ key = "level", progress = level, thickness = 3, width = 48, height = 48,
        fill = mic.open and "error" or "primary", track = "outline_variant" }),
      ui.glyph({ name = mic.muted and "microphone-off" or "microphone", size = 20, color = color, width = 20,
        translateX = -34 }),
    }) or ui.glyph({ name = mic.muted and "microphone-off" or "microphone", size = 22, color = color }),
    ui.column({ gap = 0, flexGrow = 1, translateX = level and -20 or 0 }, {
      ui.label({ text = title, fontSize = 15, fontWeight = "bold", color = color }),
      ui.label({ text = hint, fontSize = 12, color = "on_surface_variant" }),
    }),
    mic.mode == "open" and ui.button({ glyph = mic.muted and "microphone-off" or "microphone", controlSize = "sm",
      variant = mic.muted and "destructive" or "ghost", tooltip = mic.muted and "Unmute  Alt F2" or "Mute  Alt F2",
      onClick = function() request("mute") end }) or nil,
  }) }, mic.open and "error" or nil)
end

-- extra rows go under the device picker (the mixer adds its switches there).
function sections.input(audio, current, extra)
  local names, labels, source = {}, {}, nil
  for i, src in ipairs(pw.sourceChoices(audio)) do
    names[i] = src.name
    labels[i] = src.description
    if src.name == current then
      source = src
    end
  end
  local selected = table.find(names, current)
  local list = {}
  if source then
    table.insert(list, rows.volume({ key = "gain", glyph = "microphone", tooltip = "Input volume",
      value = source.volume, onChange = function(v) request("input-volume", source.name, rows.percent(v)) end }))
  end
  table.insert(list, rows.picker({ key = "device", options = labels, selectedIndex = selected and selected - 1 or nil,
    placeholder = "No input", onChange = function(i) request("input", names[tonumber(i) + 1]) end }))
  for _, r in ipairs(extra or {}) do
    table.insert(list, r)
  end
  return rows.section({ key = "input", title = "Input" }, list)
end

function sections.listeners(audio)
  if #audio.listeners == 0 then
    return nil
  end
  return ui.row({ key = "users", gap = 6, align = "center" }, {
    ui.glyph({ name = "microphone", size = 14, color = "on_surface_variant" }),
    ui.label({ text = "In use by " .. table.concat(audio.listeners, ", "), fontSize = 12,
      color = "on_surface_variant", flexGrow = 1, maxLines = 2 }),
  })
end

return sections
