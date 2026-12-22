local repo = arg[1] or "."
local pw = dofile(repo .. "/hyprland/noctalia/plugins/voice/lib/pw.luau")

local function node(id, name, class, extra)
  local props = { ["node.name"] = name, ["node.description"] = name, ["media.class"] = class }
  for k, v in pairs(extra or {}) do
    props[k] = v
  end
  return { id = id, type = "PipeWire:Interface:Node", info = { props = props } }
end

local dump = {
  node(17, "alsa_output.pci-0000_03_00.1.hdmi-stereo-extra4", "Audio/Sink",
    { ["node.nick"] = "LG ULTRAGEAR", ["node.description"] = "Navi 21/23 HDMI/DP Audio Controller Digital Stereo (HDMI 5)" }),
  node(1, "alsa_output.usb-Fuxi-H3-00.analog-stereo", "Audio/Sink", { ["device.form-factor"] = "headset" }),
  node(2, "bluez_output.E6_81_6E_2F_B8_0B.1", "Audio/Sink"),
  node(3, "voice.game", "Audio/Sink"),
  node(4, "voice.chat", "Audio/Sink"),
  node(5, "voice.media", "Audio/Sink"),
  node(6, "voice.system", "Audio/Sink"),
  node(8, "sink-sunshine-stereo", "Audio/Sink"),
  node(16, "spotifast.soloist.processing", "Audio/Sink"),
  node(9, "alsa_input.usb-Fuxi-H3-00.mono-fallback", "Audio/Source"),
  node(10, "bluez_input.E6:81:6E:2F:B8:0B", "Audio/Source"),
  node(11, "voice.mic", "Audio/Source"),
  node(13, "alsa_input.pci.monitor", "Audio/Source"),
  node(14, "Discord", "Stream/Input/Audio", { ["application.name"] = "Discord" }),
  node(18, "voice-meter", "Stream/Input/Audio", { ["application.name"] = "voice-meter" }),
  node(19, "voice-mixer-meter", "Stream/Input/Audio", { ["application.name"] = "voice-mixer-meter" }),
  { id = 15, type = "PipeWire:Interface:Metadata" },
}

local audio = pw.snapshot(dump)
local sinks = pw.sinkChoices(audio)
assert(#sinks == 3, "sinkChoices count " .. #sinks)
local hdmi
for _, s in ipairs(sinks) do
  if s.name:find("hdmi") then
    hdmi = s
  end
end
assert(hdmi.description == "LG ULTRAGEAR" and hdmi.kind == "monitor", "hdmi sink shows the monitor name")
local kinds = {}
for _, s in ipairs(sinks) do
  kinds[s.name] = s.kind
end
assert(kinds["alsa_output.usb-Fuxi-H3-00.analog-stereo"] == "headphones", "fuxi kind")
assert(kinds["bluez_output.E6_81_6E_2F_B8_0B.1"] == "bluetooth", "bluetooth kind")

assert(kinds["sink-sunshine-stereo"] == nil, "stream sink hidden with no client")
audio.defaultSink = "sink-sunshine-stereo"
local streaming = pw.sinkChoices(audio)
assert(#streaming == 4 and streaming[4].kind == "stream" and streaming[4].description == "Remote (stream)",
  "stream sink offered while it is the default")
audio.defaultSink, audio.streamPeer = "bluez_output.E6_81_6E_2F_B8_0B.1", "notebook"
streaming = pw.sinkChoices(audio)
assert(#streaming == 4 and streaming[4].description == "notebook (stream)", "stream sink kept while the peer watches")

local sources = pw.sourceChoices(audio)
assert(#sources == 1 and sources[1].name == "alsa_input.usb-Fuxi-H3-00.mono-fallback", "sourceChoices")
assert(#audio.channels == 4 and audio.channels[1].name == "voice.game", "channels in order")

assert(pw.displayName("spotifast.soloist.da8eb426") == "Spotifast", "hash id")
assert(pw.displayName("com.discordapp.Discord") == "Discord", "reverse dns")
assert(pw.displayName("org.mozilla.firefox") == "Firefox", "reverse dns lower")
assert(pw.displayName("jellyfin-desktop") == "Jellyfin Desktop", "dashed")
assert(pw.displayName("WEBRTC VoiceEngine") == "WEBRTC VoiceEngine", "already human")
assert(pw.displayName("Discord") == "Discord", "plain")

assert(#audio.listeners == 1 and audio.listeners[1] == "Discord", "the panel meter is not a listener")

assert(pw.displayName("tv.plex.Plex") == "Plex", "reverse dns with a country or short tld")
assert(pw.displayName("de.haeckerfelix.Fragments") == "Fragments", "reverse dns de")

local function link(from, to)
  return { type = "PipeWire:Interface:Link", info = { ["output-node-id"] = from, ["input-node-id"] = to } }
end

local routed = pw.snapshot({
  node(5, "voice.media", "Audio/Sink"),
  node(6, "voice.system", "Audio/Sink"),
  node(30, "spotifast.soloist.abc", "Audio/Sink", { ["node.group"] = "soloist" }),
  node(31, "spotifast.soloist.abc.output", "Stream/Output/Audio", { ["node.group"] = "soloist" }),
  node(32, "spotify", "Stream/Output/Audio", { ["application.name"] = "Spotify" }),
  node(33, "zen-a", "Stream/Output/Audio", { ["application.name"] = "Zen" }),
  node(34, "zen-b", "Stream/Output/Audio", { ["application.name"] = "Zen" }),
  link(32, 30),
  link(31, 5),
  link(34, 6),
})
local byKey = {}
for _, a in ipairs(routed.apps) do
  byKey[a.key] = a
end
assert(#routed.apps == 2 and not byKey["spotifast.soloist.abc.output"], "a filter's output half is not an app")
assert(byKey.Spotify.channel == "voice.media", "an app playing into a filter takes the filter's channel")
assert(#byKey.Spotify.route == 1 and byKey.Spotify.route[1] == 31, "moving it moves the filter output")
assert(byKey.Zen.channel == "voice.system", "channel comes from the first linked stream")
assert(#byKey.Zen.route == 2, "moving an app moves every stream")

local mic = dofile(repo .. "/hyprland/noctalia/plugins/voice/lib/mic.luau")

assert(mic.parseTreatment(nil) == true, "missing treatment file means on")
assert(mic.parseTreatment("off\n") == false, "off")
assert(mic.parseTreatment("on") == true, "on")
assert(mic.parseTreatment("junk") == true, "unreadable treatment means on")

local function audioWith(names)
  local nodes = {}
  for i, name in ipairs(names) do
    local class = name == mic.FILTER_OUT and "Audio/Source/Internal" or "Audio/Source"
    nodes[i] = node(40 + i, name, class)
  end
  local audio = pw.snapshot(nodes)
  audio.serials = {}
  for i, name in ipairs(names) do
    audio.serials[name] = 400 + i
  end
  return audio
end

local function route(names, picked, treatment, input, micIn, status, case)
  local audio = audioWith(names)
  local r = mic.route(audio.serials, pw.sourceChoices(audio), picked, treatment)
  assert(r.input == input, case .. ": input " .. tostring(r.input))
  assert(r.micIn == micIn, case .. ": micIn " .. tostring(r.micIn))
  assert(r.status == status, case .. ": status " .. tostring(r.status))
end

local usb, pci = "alsa_input.usb-x", "alsa_input.pci-a"
route({ usb, mic.FILTER_OUT }, usb, true, usb, mic.FILTER_OUT, "on", "on")
route({ usb, mic.FILTER_OUT }, usb, false, usb, usb, "off", "off")
route({ usb }, usb, true, usb, usb, "unavailable", "filter missing")
route({ pci, usb, mic.FILTER_OUT }, "alsa_input.gone", true, usb, mic.FILTER_OUT, "on", "unplugged pick falls back to USB")
route({ pci, usb }, pci, false, pci, pci, "off", "pick wins over USB")
route({ pci }, nil, false, pci, pci, "off", "no pick and no USB takes any mic")
route({}, nil, true, nil, nil, "unavailable", "no mic at all")

local feeds = mic.feeds({
  node(53, "voice.mic.in", "Stream/Input/Audio", { ["object.serial"] = 530 }),
  node(54, "alsa_input.pci-a", "Audio/Source", { ["object.serial"] = 540 }),
  node(55, "alsa_input.usb-b", "Audio/Source", { ["object.serial"] = 550 }),
  { type = "PipeWire:Interface:Metadata", props = { ["metadata.name"] = "default" }, metadata = {
    { subject = 53, key = "target.object", type = "Spa:Id", value = 550 },
  } },
  link(54, 53),
  link(54, 53),
})
-- WirePlumber can hold a target in the metadata yet stay linked to the default mic (the target
-- showed up after the stream), so what counts is the link, not the metadata.
assert(feeds[53] == 540, "feeds come from links, not from target.object")
assert(feeds[54] == nil, "a node nothing feeds has no entry")
