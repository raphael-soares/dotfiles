--!nonstrict
local State = require("./lib/state.luau")
local pw = require("./lib/pw.luau")

local RELEASE_TAIL_MS = 200
local stateDir = noctalia.expandPath("~/.local/state/voice")
local channelsFile = stateDir .. "/channels.json"
local appsFile = stateDir .. "/apps.json"
local inputFile = stateDir .. "/input"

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
  noctalia.state.set("mic", { text = label.text, tone = label.tone,
    open = State.micOpen(mic), mode = mic.mode })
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
  elseif prev.mode ~= mic.mode then
    noctalia.sound.play("on")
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

local input = noctalia.readFile(inputFile)
input = input and input:match("^%s*(.-)%s*$") or nil
local inputApplied = nil

-- Sunshine records the monitor of whatever sink is the default, so picking the soundbar mid-stream
-- also sent its audio to the other machine; it is held on its own sink, the "(stream)" output.
local streamCaptureApplied = nil
local function applyStreamCapture()
  local serial = audio.serials[pw.STREAM_SINK]
  local key = serial and audio.streamCaptureId and audio.streamCaptureId .. ":" .. serial
  if key and key ~= streamCaptureApplied then
    streamCaptureApplied = key
    run({ "pw-metadata", tostring(audio.streamCaptureId), "target.object", tostring(serial), "Spa:Id" })
  end
end

-- voice.mic.in follows the picked mic by serial, which changes when the device comes back,
-- so every snapshot points it again; with no pick it takes the first USB mic, then any mic.
local function applyInput()
  local name = input
  if not name or not audio.serials[name] then
    name = nil
    for _, s in ipairs(pw.sourceChoices(audio)) do
      if not name or (s.name:find("usb") and not name:find("usb")) then
        name = s.name
      end
    end
  end
  local serial = name and audio.serials[name]
  local key = serial and audio.micInId and audio.micInId .. ":" .. serial
  if key and key ~= inputApplied then
    inputApplied = key
    run({ "pw-metadata", tostring(audio.micInId), "target.object", tostring(serial), "Spa:Id" })
  end
  if name ~= noctalia.state.get("input") then
    noctalia.state.set("input", name)
  end
end

local function publishAudio()
  if not audio then
    return
  end
  applyInput()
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
  -- During a call the full dump is ~800 KB and decoding it overran noctalia's callback CPU budget;
  -- jq keeps only what pw.snapshot reads.
  noctalia.runAsync({ "sh", "-c", "pw-dump | jq -c '[.[] | select(.type == \"PipeWire:Interface:Node\""
    .. " or .type == \"PipeWire:Interface:Link\" or .type == \"PipeWire:Interface:Metadata\")"
    .. " | if .info.params then .info.params |= {Props} else . end]'" }, function(result)
    snapshotPending = false
    local dump = result.exitCode == 0 and noctalia.json.decode(result.stdout)
    if not dump then
      return
    end
    audio = pw.snapshot(dump)
    local remote = noctalia.getenv("XDG_RUNTIME_DIR") .. "/remote/"
    if noctalia.fileExists(remote .. "serving") then
      local peer = noctalia.readFile(remote .. "peer")
      audio.streamPeer = type(peer) == "string" and noctalia.string.trim(peer) or "Remote"
    end
    audio.outIds, audio.serials = {}, {}
    for _, o in ipairs(dump) do
      local p = o.info and o.info.props
      if o.type == "PipeWire:Interface:Node" and p and p["node.name"] then
        audio.serials[p["node.name"]] = p["object.serial"]
        if p["node.name"]:find("^voice%..*%.out$") then
          audio.outIds[p["node.name"]] = o.id
        elseif p["node.name"] == "voice.mic.in" then
          audio.micInId = o.id
        elseif p["node.name"] == "sunshine" then
          audio.streamCaptureId = o.id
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
    applyStreamCapture()
    publishAudio()
  end)
end

local extras = { hear = false }

-- runAsync returns no handle, so the loopback is found again by its node name.
-- It taps the physical mic before the Push to Talk mute and skips the channels, so the check never depends on them.
local function setHear(on)
  local source = noctalia.state.get("input")
  if on and not extras.hear and source then
    local sink = audio and audio.defaultSink or "@DEFAULT_SINK@"
    run({ "pw-loopback", "-n", "voice.monitor", "-C", source, "-P", sink })
  elseif not on then
    run({ "pkill", "-f", "pw-loopback -n voice.monitor" })
  end
  extras.hear = on
  noctalia.state.set("extras", extras)
end

local dirtyAt = nil

local function handle(event, a1, a2)
  if event == "talk-press" or event == "talk-release" or event == "mode" then
    applyMic(event)
  elseif event == "output" and a1 then
    run({ "pactl", "set-default-sink", a1 })
  elseif event == "input" and a1 then
    input = a1
    noctalia.mkdirAll(stateDir)
    noctalia.writeFile(inputFile, a1)
    publishAudio()
    if extras.hear then
      local sink = audio and audio.defaultSink or "@DEFAULT_SINK@"
      run({ "sh", "-c", "pkill -f '[p]w-loopback -n voice.monitor'; exec pw-loopback -n voice.monitor -C \"$1\" -P \"$2\"",
        "sh", a1, sink })
    end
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

run({ "pactl", "set-source-mute", "voice.mic", "1" })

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
