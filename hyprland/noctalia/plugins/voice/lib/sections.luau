--!nonstrict
-- Cards shared by the Sound panel, the Voice panel and the mixer, so the three draw the same thing.
local pw = require("./pw.luau")
local layout = require("./layout.luau")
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
  return layout.section({ key = "output", title = "Output",
    trailing = ui.button({ glyph = master.muted and "volume-off" or "volume", controlSize = "sm",
      variant = master.muted and "destructive" or "ghost", tooltip = master.muted and "Unmute" or "Mute",
      onClick = function() request("master-mute") end }) }, {
    rows.volume({ key = "master", glyph = rows.deviceGlyph(current and sinks[current].kind), tooltip = "Output volume",
      value = master.volume, onChange = function(v) request("master-volume", rows.percent(v)) end }),
    rows.picker({ key = "device", options = labels, selectedIndex = current and current - 1 or nil,
      placeholder = "No output", onChange = function(i) request("output", names[tonumber(i) + 1]) end }),
  })
end

function sections.switchRow(key, label, checked, event, enabled)
  return layout.item({ key = key }, {
    ui.label({ text = label, flexGrow = 1, color = enabled == false and "on_surface_variant" or nil }),
    ui.toggle({ checked = checked, enabled = enabled ~= false,
      onChange = function(v) request(event, v == "true" and "on" or "off") end }),
  })
end

-- extra rows go under Noise Removal (the mixer adds its switches there).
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
  local t = noctalia.state.get("treatment")
  if type(t) == "table" then
    local available = t.status ~= "unavailable"
    table.insert(list, sections.switchRow("treatment", available and "Noise Removal" or "Noise removal unavailable",
      t.on and available, "treatment", available))
  end
  for _, r in ipairs(extra or {}) do
    table.insert(list, r)
  end
  return layout.section({ key = "input", title = "Input" }, list)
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

-- The microphone controls, the same in the mic widget's panel and the mixer's Microphone page.
-- bars is a spectrum.new() the caller starts and stops; height sizes its card.
function sections.microphone(audio, bars, height)
  local list = {}
  for i, v in ipairs(bars.bars) do
    table.insert(list, ui.box({ key = tostring(i), width = math.floor(height / 11), radius = 3, fill = "primary",
      height = math.max(3, math.floor(v * height)) }))
  end
  local extras = noctalia.state.get("extras") or {}
  local body = {
    layout.card("monitor", { ui.row({ gap = 3, align = "end", justify = "center", height = height }, list) }),
    sections.input(audio, noctalia.state.get("input"), {
      sections.switchRow("hear", "Hear Myself", extras.hear == true, "hear"),
    }),
  }
  table.insert(body, sections.listeners(audio))
  return body
end

return sections
