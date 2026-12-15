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
  return rows.card("state", { ui.row({ gap = 12, align = "center" }, {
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
  }) }, mic.open and "error" or nil)
end

local function render()
  local mic = noctalia.state.get("mic")
  local audio = noctalia.state.get("audio")
  if type(mic) ~= "table" or type(audio) ~= "table" then
    panel.render(ui.label({ text = "Loading", color = "on_surface_variant" }))
    return
  end
  local open = mic.mode == "open"
  local current = noctalia.state.get("input")
  local names, labels, source = {}, {}, nil
  for i, src in ipairs(pw.sourceChoices(audio)) do
    names[i] = src.name
    labels[i] = src.description
    if src.name == current then
      source = src
    end
  end
  local selected = table.find(names, current)
  local inputRows = {}
  if source then
    table.insert(inputRows, ui.row({ key = "gain", gap = 8, align = "center" }, {
      ui.slider({ min = 0, max = 1, step = 0.01, value = math.min(source.volume, 1), flexGrow = 1,
        onChange = function(v) request("input-volume", source.name, string.format("%d%%", math.floor(tonumber(v) * 100 + 0.5))) end }),
      ui.row({ width = 48, justify = "end" }, { ui.label({ text = string.format("%d%%", math.floor(source.volume * 100 + 0.5)),
        fontWeight = "bold" }) }),
    }))
  end
  table.insert(inputRows, rows.picker({ key = "device", glyph = "microphone", options = labels, selectedIndex = selected and selected - 1 or nil,
    placeholder = "No input", onChange = function(i) request("input", names[tonumber(i) + 1]) end }))
  local list = rows.page(rows.panelTitle("Voice"), {
    stateCard(mic),
    rows.section({ key = "mode", title = "Mode",
      trailing = ui.label({ text = "Alt F3", fontSize = 12, color = "on_surface_variant" }) }, {
      rows.picker({ key = "modes", glyph = mic.muted and "microphone-off" or (open and "broadcast" or "hand-finger"), options = { "Push to Talk", "Open Mic", "Muted" },
        selectedIndex = mic.muted and 2 or (open and 1 or 0),
        onChange = function(index)
          local value = ({ "ptt", "open", "muted" })[tonumber(index) + 1]
          if value == "muted" then
            if not mic.muted then request("mute") end
            return
          end
          -- While muted, mode only changes what unmute returns to, so set it first.
          if (value == "open") ~= open then request("mode") end
          if mic.muted then request("mute") end
        end }),
    }),
    rows.section({ key = "input", title = "Input" }, inputRows),
  })
  if #audio.listeners > 0 then
    table.insert(list, ui.row({ key = "users", gap = 6, align = "center" }, {
      ui.glyph({ name = "microphone", size = 14, color = "on_surface_variant" }),
      ui.label({ text = "In use by " .. table.concat(audio.listeners, ", "), fontSize = 12,
        color = "on_surface_variant", flexGrow = 1, maxLines = 2 }),
    }))
  end
  panel.render(ui.column({ gap = 12, padding = 4 }, list))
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
