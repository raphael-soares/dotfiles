--!nonstrict
local State = require("./lib/state.luau")
local pw = require("./lib/pw.luau")

local RELEASE_TAIL_MS = 200
local stateDir = noctalia.expandPath("~/.local/state/voice")
local channelsFile = stateDir .. "/channels.json"
local appsFile = stateDir .. "/apps.json"

local mic = State.initial()
local releaseAt = nil
local audio = nil
local channelTargets = {}
local appTargets = {}

local function run(argv)
  noctalia.runAsync(argv)
end

local function publishMic()
  local label = State.label(mic)
  noctalia.state.set("mic", { text = label.text, tone = label.tone, returnLive = label.returnLive,
    open = State.micOpen(mic), mode = mic.mode, muted = mic.muted })
end

-- A screenshot editor is a fullscreen window, which overlay layers still cover, so it hides the indicator.
local capturing = false

local function setMic(next)
  local prev = mic
  mic = next
  if State.micOpen(prev) ~= State.micOpen(mic) then
    local open = State.micOpen(mic)
    run({ "pactl", "set-source-mute", "voice.mic", open and "0" or "1" })
    noctalia.sound.play(open and "on" or "off")
    if open and not capturing then
      noctalia.layer.show("mic-indicator")
    else
      noctalia.layer.hide("mic-indicator")
    end
  elseif prev.mode ~= mic.mode or prev.muted ~= mic.muted then
    noctalia.sound.play(mic.muted and "off" or "on")
  end
  local osd = State.osd(prev, mic)
  if osd then
    noctalia.osd.show(State.micOpen(mic) and "microphone" or "microphone-off", osd,
      { inactive = not State.micOpen(mic) })
  end
  publishMic()
end

local function applyMic(event)
  if event == "talk-press" then
    releaseAt = nil
  elseif event == "talk-release" and mic.talking then
    releaseAt = noctalia.nowMs() + RELEASE_TAIL_MS
    return
  end
  setMic(State.apply(mic, event))
end

local function saveTargets()
  noctalia.mkdirAll(stateDir)
  noctalia.writeFile(channelsFile, noctalia.json.encode(channelTargets))
  noctalia.writeFile(appsFile, noctalia.json.encode(appTargets))
end

-- WirePlumber only stores a move whose target.object is the sink's object.serial; a node name
-- still links but is forgotten.
local function moveStream(id, sink)
  local serial = audio and audio.serials and audio.serials[sink]
  if serial then
    run({ "pw-metadata", tostring(id), "target.object", tostring(serial), "Spa:Id" })
  end
end

local function applyTarget(channel, sink)
  local id = audio and audio.outIds and audio.outIds[channel .. ".out"]
  if not id then
    return
  end
  if sink == nil or sink == "output" then
    run({ "pw-metadata", "-d", tostring(id), "target.object" })
  else
    moveStream(id, sink)
  end
end

-- Apps behind a filter (Spotifast) reach the channels through a stream with a fresh name each
-- run, which WirePlumber cannot key, so the plugin puts every remembered app back itself.
local function applyApps()
  for _, app in ipairs(audio.apps) do
    local want = appTargets[app.key]
    if want and app.channel and app.channel ~= want then
      for _, id in ipairs(app.route or app.ids) do
        moveStream(id, want)
      end
    end
  end
end

local function publishAudio()
  if not audio then
    return
  end
  for _, c in ipairs(audio.channels) do
    c.target = channelTargets[c.name] or "output"
  end
  noctalia.state.set("audio", audio)
end

local snapshotPending = false
local targetsApplied = false

local function snapshot()
  if snapshotPending then
    return
  end
  snapshotPending = true
  noctalia.runAsync({ "pw-dump" }, function(result)
    snapshotPending = false
    local dump = result.exitCode == 0 and noctalia.json.decode(result.stdout)
    if not dump then
      return
    end
    audio = pw.snapshot(dump)
    audio.outIds, audio.serials = {}, {}
    for _, o in ipairs(dump) do
      local p = o.info and o.info.props
      if o.type == "PipeWire:Interface:Node" and p and p["node.name"] then
        audio.serials[p["node.name"]] = p["object.serial"]
        if p["node.name"]:find("^voice%..*%.out$") then
          audio.outIds[p["node.name"]] = o.id
        end
      end
    end
    if not targetsApplied then
      targetsApplied = true
      for channel, sink in pairs(channelTargets) do
        applyTarget(channel, sink)
      end
    end
    applyApps()
    publishAudio()
  end)
end

local presetFile = noctalia.expandPath("~/.var/app/com.github.wwmm.easyeffects/data/easyeffects/input/Microphone.json")
local extras = { noise = false, hear = false }

local function readNoise()
  local raw = noctalia.readFile(presetFile)
  local preset = raw and noctalia.json.decode(raw)
  local stage = preset and preset.input and preset.input["deepfilternet#0"]
  extras.noise = stage ~= nil and not stage.bypass
  return preset
end

-- Only the DeepFilterNet stage is bypassed: the global bypass would also hit the output side.
local function setNoise(on)
  local preset = readNoise()
  if not preset or not preset.input["deepfilternet#0"] then
    return
  end
  preset.input["deepfilternet#0"].bypass = not on
  noctalia.writeFile(presetFile, noctalia.json.encode(preset))
  run({ "flatpak", "run", "--command=easyeffects", "com.github.wwmm.easyeffects", "-l", "Microphone" })
  extras.noise = on
  noctalia.state.set("extras", extras)
end

-- runAsync returns no handle, so the loopback is found again by its node name.
-- It taps the processed mic before the Push to Talk mute and skips the channels, so the check never depends on them.
local function setHear(on)
  if on and not extras.hear then
    local sink = audio and audio.defaultSink or "@DEFAULT_SINK@"
    run({ "pw-loopback", "-n", "voice.monitor", "-C", "easyeffects_source", "-P", sink })
  elseif not on then
    run({ "pkill", "-f", "pw-loopback -n voice.monitor" })
  end
  extras.hear = on
  noctalia.state.set("extras", extras)
end

local dirtyAt = nil

local function handle(event, a1, a2)
  if event == "talk-press" or event == "talk-release" or event == "mute" or event == "mode" then
    applyMic(event)
  elseif event == "output" and a1 then
    run({ "pactl", "set-default-sink", a1 })
  elseif event == "input" and a1 then
    run(pw.inputCommand(a1))
    noctalia.state.set("input", a1)
  elseif event == "channel" and a1 and a2 then
    channelTargets[a1] = a2 ~= "output" and a2 or nil
    saveTargets()
    applyTarget(a1, a2)
    publishAudio()
  elseif event == "channel-volume" and a1 and a2 then
    run({ "pactl", "set-sink-volume", a1, string.format("%d%%", math.floor(tonumber(a2) * 100 + 0.5)) })
  elseif event == "channel-mute" and a1 then
    run({ "pactl", "set-sink-mute", a1, "toggle" })
  elseif event == "app" and a1 and a2 and audio then
    appTargets[a1] = a2
    saveTargets()
    for _, app in ipairs(audio.apps) do
      if app.key == a1 then
        for _, id in ipairs(app.route or app.ids) do
          moveStream(id, a2)
        end
      end
    end
  elseif event == "master-volume" and a1 then
    run({ "pactl", "set-sink-volume", "@DEFAULT_SINK@", a1 })
  elseif event == "input-volume" and a1 and a2 then
    run({ "pactl", "set-source-volume", a1, a2 })
  elseif event == "master-mute" then
    run({ "pactl", "set-sink-mute", "@DEFAULT_SINK@", "toggle" })
  elseif event == "noise" and a1 then
    setNoise(a1 == "on")
  elseif event == "hear" and a1 then
    setHear(a1 == "on")
  elseif event == "capture" and a1 then
    capturing = a1 == "on"
    if not capturing and State.micOpen(mic) then
      noctalia.layer.show("mic-indicator")
    else
      noctalia.layer.hide("mic-indicator")
    end
  end
end

local raw = noctalia.readFile(channelsFile)
channelTargets = raw and noctalia.json.decode(raw) or {}
raw = noctalia.readFile(appsFile)
appTargets = raw and noctalia.json.decode(raw) or {}

noctalia.sound.load("on", "sounds/on.ogg", function() end)
noctalia.sound.load("off", "sounds/off.ogg", function() end)

local rc = noctalia.readFile("~/.var/app/com.github.wwmm.easyeffects/config/easyeffects/db/easyeffectsrc")
noctalia.state.set("input", rc and string.match(rc, "\ninputDevice=([^\n]+)") or nil)

run({ "pactl", "set-source-mute", "voice.mic", "1" })
readNoise()
setHear(false)
publishMic()
snapshot()

-- pactl subscribe ends when PipeWire restarts; the loop brings it back so the panels keep updating.
noctalia.runStream("while :; do pactl subscribe; sleep 1; done", function(line)
  if line:find("sink") or line:find("source") or line:find("server") then
    dirtyAt = dirtyAt or noctalia.nowMs() + 100
  end
end)

noctalia.setUpdateInterval(25)

function update()
  local now = noctalia.nowMs()
  if releaseAt and now >= releaseAt then
    releaseAt = nil
    setMic(State.apply(mic, "talk-release"))
  end
  if dirtyAt and now >= dirtyAt then
    dirtyAt = nil
    snapshot()
  end
end

local lastRequest = 0
noctalia.state.watch("request", function(r)
  if type(r) == "table" and r.n and r.n > lastRequest then
    lastRequest = r.n
    handle(r.event, r.arg1, r.arg2)
  end
end)

function onIpc(event, payload)
  local words = { event }
  for w in string.gmatch(tostring(payload or ""), "%S+") do
    table.insert(words, w)
  end
  handle(words[1], words[2], words[3])
end

function onResume()
  snapshot()
end

function onExit()
  noctalia.runAsync({ "pactl", "set-source-mute", "voice.mic", "1" })
  noctalia.runAsync({ "pkill", "-f", "pw-loopback -n voice.monitor" })
end
