--!nonstrict
local pw = require("./lib/pw.luau")
local request = require("./lib/request.luau")

local level = 0
local meterOn = false

local function status(mic)
  if mic.muted then
    return "Muted, returns to " .. (mic.mode == "open" and "open mic" or "push to talk")
  end
  if mic.mode == "open" then
    return "Open mic, live"
  end
  return mic.open and "Push to talk, talking" or "Push to talk, mic closed"
end

local function render()
  local mic = noctalia.state.get("mic")
  local audio = noctalia.state.get("audio")
  if type(mic) ~= "table" or type(audio) ~= "table" then
    panel.render(ui.label({ text = "Loading" }))
    return
  end
  local sources = pw.sourceChoices(audio)
  local names, selected = {}, -1
  local current = noctalia.state.get("input")
  for i, s in ipairs(sources) do
    table.insert(names, s.description)
    if s.name == current then
      selected = i - 1
    end
  end
  local listeners = #audio.listeners > 0 and table.concat(audio.listeners, ", ") or "nobody"
  panel.render(ui.column({ gap = 12, padding = 4 }, {
    ui.label({ text = status(mic), fontSize = 14, fontWeight = "bold",
      color = mic.open and "error" or "on_surface" }),
    ui.segmented({ key = "mode", options = { "Push to talk", "Open mic" },
      selectedIndex = mic.mode == "open" and 1 or 0, onChange = function(index)
        if (tonumber(index) == 1) ~= (mic.mode == "open") then request("mode") end
      end }),
    ui.button({ key = "mute", text = mic.muted and "Unmute" or "Mute",
      glyph = mic.muted and "microphone" or "microphone-off",
      variant = mic.muted and "primary" or "default", onClick = function() request("mute") end }),
    ui.label({ text = "Input", fontSize = 13, fontWeight = "bold", color = "primary" }),
    ui.select({ key = "input", options = names, selectedIndex = selected, placeholder = "Choose a mic",
      onChange = function(index)
        local s = sources[tonumber(index) + 1]
        if s then request("input", s.name) end
      end }),
    ui.progress({ key = "level", progress = level, fill = mic.open and "error" or "primary" }),
    ui.label({ text = "Listening: " .. listeners, color = "on_surface_variant" }),
    ui.separator({}),
    ui.label({ text = "ALT+F1 talk   ALT+F2 mute   ALT+F3 mode", color = "on_surface_variant", fontSize = 12 }),
  }))
end

noctalia.state.watch("mic", function() render() end)
noctalia.state.watch("audio", function() render() end)
noctalia.state.watch("input", function() render() end)

local function startMeter()
  if meterOn then
    return
  end
  meterOn = true
  noctalia.runStream("parec -d voice.mic --raw --format=s16le --channels=1 --rate=8000 --latency-msec=50"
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

function onClose()
  meterOn = false
  level = 0
end
