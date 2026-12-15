--!nonstrict
local State = require("./lib/state.luau")
local pw = require("./lib/pw.luau")
local mix = require("./lib/mix.luau")

local RELEASE_TAIL_MS = 200
local stateDir = noctalia.expandPath("~/.local/state/voice")
local channelsFile = stateDir .. "/channels.json"
-- Faders are saved because balance lowers the real node volume underneath them.
local fadersFile = stateDir .. "/faders.json"

local mic = State.initial()
local releaseAt = nil
local audio = nil
local channelTargets = {}
local faders = {}
local balance = 0

local function run(argv)
  noctalia.runAsync(argv)
end

local function publishMic()
  local label = State.label(mic)
  noctalia.state.set("mic", { text = label.text, tone = label.tone, returnLive = label.returnLive,
    open = State.micOpen(mic), mode = mic.mode, muted = mic.muted })
end

local function setMic(next)
  local prev = mic
  mic = next
  if State.micOpen(prev) ~= State.micOpen(mic) then
    local open = State.micOpen(mic)
    run({ "pactl", "set-source-mute", "voice.mic", open and "0" or "1" })
    noctalia.sound.play(open and "on" or "off")
    if open then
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
end

local function applyTarget(channel, sink)
  local id = audio and audio.outIds and audio.outIds[channel .. ".out"]
  if not id then
    return
  end
  if sink == nil or sink == "output" then
    run({ "pw-metadata", "-d", tostring(id), "target.object" })
  else
    run({ "pw-metadata", tostring(id), "target.object", sink })
  end
end

local function publishAudio()
  if not audio then
    return
  end
  for _, c in ipairs(audio.channels) do
    c.target = channelTargets[c.name] or "output"
    local balanced = c.name == "voice.game" or c.name == "voice.chat"
    c.fader = balanced and faders[c.name] or c.volume
  end
  audio.balance = balance
  noctalia.state.set("audio", audio)
end

local function setSinkVolume(name, v)
  run({ "pactl", "set-sink-volume", name, string.format("%d%%", math.floor(v * 100 + 0.5)) })
end

local function applyBalance()
  local game, chat = faders["voice.game"], faders["voice.chat"]
  if not game or not chat then
    return
  end
  local g, c = mix.balanced(game, chat, balance)
  setSinkVolume("voice.game", g)
  setSinkVolume("voice.chat", c)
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
    audio.outIds = {}
    for _, o in ipairs(dump) do
      local p = o.info and o.info.props
      if o.type == "PipeWire:Interface:Node" and p and (p["node.name"] or ""):find("^voice%..*%.out$") then
        audio.outIds[p["node.name"]] = o.id
      end
    end
    if not targetsApplied then
      targetsApplied = true
      for channel, sink in pairs(channelTargets) do
        applyTarget(channel, sink)
      end
      for _, c in ipairs(audio.channels) do
        faders[c.name] = faders[c.name] or c.volume
      end
      applyBalance()
    end
    publishAudio()
  end)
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
  elseif event == "channel-volume" and a1 and a2 and tonumber(a2) then
    faders[a1] = tonumber(a2)
    noctalia.mkdirAll(stateDir)
    noctalia.writeFile(fadersFile, noctalia.json.encode(faders))
    if a1 == "voice.game" or a1 == "voice.chat" then
      applyBalance()
    else
      setSinkVolume(a1, faders[a1])
    end
    publishAudio()
  elseif event == "balance" and tonumber(a1) then
    balance = math.max(-1, math.min(1, tonumber(a1)))
    applyBalance()
    publishAudio()
  elseif event == "channel-mute" and a1 then
    run({ "pactl", "set-sink-mute", a1, "toggle" })
  elseif event == "app" and a1 and a2 and audio then
    for _, app in ipairs(audio.apps) do
      if app.key == a1 then
        for _, id in ipairs(app.route or app.ids) do
          run({ "pw-metadata", tostring(id), "target.object", a2 })
        end
      end
    end
  elseif event == "app-volume" and a1 and a2 and audio then
    -- wpctl takes PipeWire node ids and the same cubic scale the panel shows.
    for _, app in ipairs(audio.apps) do
      if app.key == a1 then
        for _, id in ipairs(app.ids) do
          run({ "wpctl", "set-volume", tostring(id), a2 })
        end
      end
    end
  elseif event == "master-volume" and a1 then
    run({ "pactl", "set-sink-volume", "@DEFAULT_SINK@", a1 })
  elseif event == "input-volume" and a1 and a2 then
    run({ "pactl", "set-source-volume", a1, a2 })
  elseif event == "master-mute" then
    run({ "pactl", "set-sink-mute", "@DEFAULT_SINK@", "toggle" })
  end
end

local raw = noctalia.readFile(channelsFile)
channelTargets = raw and noctalia.json.decode(raw) or {}
local rawFaders = noctalia.readFile(fadersFile)
faders = rawFaders and noctalia.json.decode(rawFaders) or {}

noctalia.sound.load("on", "sounds/on.ogg", function() end)
noctalia.sound.load("off", "sounds/off.ogg", function() end)

local rc = noctalia.readFile("~/.var/app/com.github.wwmm.easyeffects/config/easyeffects/db/easyeffectsrc")
noctalia.state.set("input", rc and string.match(rc, "\ninputDevice=([^\n]+)") or nil)

run({ "pactl", "set-source-mute", "voice.mic", "1" })
publishMic()
snapshot()

noctalia.runStream("pactl subscribe", function(line)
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
end
