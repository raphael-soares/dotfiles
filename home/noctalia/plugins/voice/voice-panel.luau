--!nonstrict
local pw = require("./lib/pw.luau")
local request = require("./lib/request.luau")
local rows = require("./lib/rows.luau")

local level = 0
local meterOn = false

local function headline(mic)
  if mic.muted then
    return "Muted", mic.mode == "open" and "Unmute returns to Open Mic" or "Unmute returns to Push to Talk"
  end
  if mic.mode == "open" then
    return "Open Mic", "Everyone can hear you"
  end
  if mic.open then
    return "Talking", "Release Alt F1 to stop"
  end
  return "Push to Talk", "Hold Alt F1 to talk"
end

local function stateCard(mic)
  local title, hint = headline(mic)
  local color = mic.open and "error" or (mic.muted and "on_surface_variant" or "on_surface")
  return ui.row({ key = "state", gap = 12, align = "center", padding = 12, radius = 12, fill = "surface_container",
    border = mic.open and "error" or "outline_variant", borderWidth = 1 }, {
    ui.row({ gap = 0, align = "center", width = 68 }, {
      ui.ring({ key = "level", progress = level, thickness = 3, width = 48, height = 48,
        fill = mic.open and "error" or "primary", track = "outline_variant" }),
      ui.glyph({ name = mic.muted and "microphone-off" or "microphone", size = 20, color = color, width = 20,
        translateX = -34 }),
    }),
    ui.column({ gap = 0, flexGrow = 1, translateX = -20 }, {
      ui.label({ text = title, fontSize = 15, fontWeight = "bold", color = color }),
      ui.label({ text = hint, fontSize = 12, color = "on_surface_variant" }),
    }),
    ui.button({ glyph = mic.muted and "microphone-off" or "microphone", controlSize = "sm",
      variant = mic.muted and "destructive" or "ghost", tooltip = mic.muted and "Unmute  Alt F2" or "Mute  Alt F2",
      onClick = function() request("mute") end }),
  })
end

local function render()
  local mic = noctalia.state.get("mic")
  local audio = noctalia.state.get("audio")
  if type(mic) ~= "table" or type(audio) ~= "table" then
    panel.render(ui.label({ text = "Loading", color = "on_surface_variant" }))
    return
  end
  local open = mic.mode == "open"
  local inputs = {}
  local current = noctalia.state.get("input")
  for _, s in ipairs(pw.sourceChoices(audio)) do
    table.insert(inputs, rows.device({ key = "in:" .. s.name, glyph = rows.deviceGlyph("mic"), label = s.description,
      selected = s.name == current, onClick = function() request("input", s.name) end }))
  end
  local list = {
    rows.panelTitle("Voice"),
    stateCard(mic),
    rows.card({ key = "mode", title = "Mode",
      trailing = ui.label({ text = "Alt F3", fontSize = 12, color = "on_surface_variant" }) }, {
      rows.action({ key = "ptt", label = "Push to Talk", selected = not open,
        onClick = function() if open then request("mode") end end }),
      rows.action({ key = "open", label = "Open Mic", selected = open,
        onClick = function() if not open then request("mode") end end }),
    }),
    rows.card({ key = "input", title = "Input" }, inputs),
  }
  if #audio.listeners > 0 then
    table.insert(list, ui.row({ key = "users", gap = 6, align = "center", paddingH = 4 }, {
      ui.glyph({ name = "microphone", size = 14, color = "on_surface_variant" }),
      ui.label({ text = "In use by " .. table.concat(audio.listeners, ", "), fontSize = 12,
        color = "on_surface_variant", flexGrow = 1, maxLines = 2 }),
    }))
  end
  panel.render(ui.column({ gap = 10, padding = 4 }, list))
end

noctalia.state.watch("mic", function() render() end)
noctalia.state.watch("audio", function() render() end)
noctalia.state.watch("input", function() render() end)

local function startMeter()
  if meterOn then
    return
  end
  meterOn = true
  noctalia.runStream("parec --client-name=voice-meter -d voice.mic --raw --format=s16le --channels=1 --rate=8000 --latency-msec=50"
    .. " | od -An -td2 -w800 -v", function(line)
    if not meterOn then
      return
    end
    local peak = 0
    for v in string.gmatch(line, "%-?%d+") do
      local a = math.abs(tonumber(v))
      if a > peak then peak = a end
    end
    level = math.min(1, peak / 32768)
    render()
  end)
end

function onOpen()
  render()
  startMeter()
end

-- runStream returns no handle, so the meter is stopped by its client name.
local function stopMeter()
  meterOn = false
  level = 0
  noctalia.runAsync({ "pkill", "-f", "client-name=voice-meter" })
end

function onClose()
  stopMeter()
end
