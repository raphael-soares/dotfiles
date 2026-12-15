-- Plain Lua subset on purpose: tests/voice.sh runs this file with stock Lua.
local pw = {}

pw.channels = {
  { name = "voice.game", label = "Game" },
  { name = "voice.chat", label = "Chat" },
  { name = "voice.media", label = "Media" },
  { name = "voice.system", label = "System" },
}

local function ours(name)
  return name:find("^voice%.") or name:find("^easyeffects") or name:find("^ee_")
    or name:find("^sink%-sunshine")
end

function pw.kind(n)
  local name = n.name
  if name:find("^bluez_") then
    return "bluetooth"
  end
  if name:find("hdmi") or name:find("iec958") then
    return "monitor"
  end
  local ff = n.formFactor or ""
  if ff == "headset" or ff == "headphone" or name:find("usb") then
    return "headphones"
  end
  return "speakers"
end

local vendorPrefixes = { com = true, org = true, io = true, dev = true, net = true, app = true }

function pw.displayName(raw)
  if raw:find(" ") then
    return raw
  end
  local parts = {}
  for part in raw:gmatch("[^%.]+") do
    table.insert(parts, part)
  end
  local base = vendorPrefixes[parts[1]] and parts[#parts] or parts[1] or raw
  local words = {}
  for word in base:gmatch("[^%-_]+") do
    table.insert(words, word:sub(1, 1):upper() .. word:sub(2))
  end
  return table.concat(words, " ")
end

local function volumeOf(info)
  local props = info.params and info.params.Props and info.params.Props[1]
  if not props then
    return 1, false
  end
  local v = props.channelVolumes and props.channelVolumes[1] or props.volume or 1
  return v ^ (1 / 3), props.mute == true
end

local function defaultSink(dump)
  for _, o in ipairs(dump) do
    if o.type == "PipeWire:Interface:Metadata" and o.props and o.props["metadata.name"] == "default" then
      for _, m in ipairs(o.metadata or {}) do
        if m.key == "default.audio.sink" and type(m.value) == "table" then
          return m.value.name
        end
      end
    end
  end
  return nil
end

function pw.snapshot(dump)
  local audio = { sinks = {}, sources = {}, channels = {}, apps = {}, listeners = {},
    master = { volume = 1, muted = false } }
  audio.defaultSink = defaultSink(dump)
  local byName, ids, seenApp = {}, {}, {}
  for _, o in ipairs(dump) do
    if o.type == "PipeWire:Interface:Node" and o.info and o.info.props then
      local p = o.info.props
      local name = p["node.name"] or ""
      local class = p["media.class"] or ""
      local volume, muted = volumeOf(o.info)
      local n = { id = o.id, name = name, description = p["node.nick"] or p["node.description"] or name,
        formFactor = p["device.form-factor"], volume = volume, muted = muted, class = class }
      byName[name] = n
      ids[o.id] = n
      if class == "Audio/Sink" then
        n.kind = pw.kind(n)
        table.insert(audio.sinks, n)
      elseif class:find("^Audio/Source") then
        table.insert(audio.sources, n)
      elseif class == "Stream/Output/Audio" and not ours(name) then
        local key = p["application.name"] or p["application.id"] or name
        if not seenApp[key] then
          seenApp[key] = true
          table.insert(audio.apps, { key = key, label = pw.displayName(key),
            icon = p["application.icon-name"] or p["application.process.binary"], ids = {} })
        end
        for _, a in ipairs(audio.apps) do
          if a.key == key then
            table.insert(a.ids, o.id)
          end
        end
      elseif class == "Stream/Input/Audio" and not ours(name) and not name:find("^gsr")
        and p["application.name"] ~= "voice-meter" then
        table.insert(audio.listeners, pw.displayName(p["application.name"] or name))
      end
    end
  end
  for _, c in ipairs(pw.channels) do
    local n = byName[c.name]
    table.insert(audio.channels, { name = c.name, label = c.label,
      volume = n and n.volume or 1, muted = n and n.muted or false, target = "output" })
  end
  local master = audio.defaultSink and byName[audio.defaultSink]
  if master then
    audio.master = { volume = master.volume, muted = master.muted }
  end
  audio.links = {}
  for _, o in ipairs(dump) do
    if o.type == "PipeWire:Interface:Link" and o.info then
      local out, inp = ids[o.info["output-node-id"]], ids[o.info["input-node-id"]]
      if out and inp then
        audio.links[out.id] = inp.name
      end
    end
  end
  for _, a in ipairs(audio.apps) do
    a.channel = audio.links[a.ids[1]]
  end
  return audio
end

function pw.groupApps(audio)
  local groups, byName, other = {}, {}, {}
  for _, c in ipairs(audio.channels) do
    local g = { channel = c, apps = {} }
    table.insert(groups, g)
    byName[c.name] = g
  end
  for _, a in ipairs(audio.apps) do
    local g = a.channel and byName[a.channel]
    table.insert(g and g.apps or other, a)
  end
  return { groups = groups, other = other }
end

function pw.sinkChoices(audio)
  local out = {}
  for _, s in ipairs(audio.sinks) do
    if s.name:find("^alsa_") or s.name:find("^bluez_") then
      table.insert(out, s)
    end
  end
  return out
end

function pw.sourceChoices(audio)
  local out = {}
  for _, s in ipairs(audio.sources) do
    if s.name:find("^alsa_input%.") and not s.name:find("%.monitor$") then
      table.insert(out, s)
    end
  end
  return out
end

function pw.inputCommand(name)
  return { noctalia.pluginDir() .. "/bin/voice-set-input", name }
end

return pw
