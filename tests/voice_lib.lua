local repo = arg[1] or "."
local State = dofile(repo .. "/home/noctalia/plugins/voice/lib/state.luau")

local function run(...)
  local s = State.initial()
  for _, e in ipairs({ ... }) do
    s = State.apply(s, e)
  end
  return s
end

local function expect(s, text, open, case)
  local got = State.label(s).text
  assert(got == text, case .. ": label " .. got .. ", want " .. text)
  assert(State.micOpen(s) == open, case .. ": micOpen " .. tostring(State.micOpen(s)))
end

expect(run(), "Push to Talk", false, "initial")
expect(run("talk-press"), "Talking", true, "press in PTT")
expect(run("talk-press", "talk-release"), "Push to Talk", false, "release in PTT")

expect(run("mute"), "Push to Talk", false, "mute does nothing in push to talk")
expect(run("mute", "talk-press"), "Talking", true, "push to talk still works after a mute press")

local mutedOpen = run("mode", "mute")
expect(mutedOpen, "Muted", false, "mute in open")
assert(State.label(mutedOpen).returnLive == true, "muted open mic warns that unmute is live")
expect(run("mode", "mute", "mute"), "LIVE", true, "unmute returns to open")
expect(run("mode", "mute", "talk-press"), "Muted", false, "push to talk key does nothing while muted")

expect(run("mode", "mute", "mode"), "Push to Talk", false, "leaving open mic drops the mute")
expect(run("mode", "mute", "mode", "mode"), "LIVE", true, "coming back to open mic is unmuted")

expect(run("talk-press", "mode"), "LIVE", true, "mode while talking")
expect(run("talk-press", "mode", "talk-release"), "LIVE", true, "release after mode while talking")
expect(run("mode", "talk-press", "talk-release"), "LIVE", true, "press and release in open")
expect(run("mode", "mode"), "Push to Talk", false, "mode back to ptt")

local function same(a, b)
  return a.mode == b.mode and a.muted == b.muted and a.talking == b.talking
end
assert(same(run("mode", "reset"), State.initial()), "reset from LIVE")
assert(same(run("mode", "mute", "reset"), State.initial()), "reset from Muted")
assert(same(run("talk-press", "reset"), State.initial()), "reset while talking")

local base = State.initial()
assert(same(State.apply(base, "bogus"), base), "unknown event")
assert(same(base, State.initial()), "apply must not mutate its input")
State.apply(base, "mode")
assert(base.mode == "ptt", "apply must not mutate its input")

assert(State.osd(run(), run("talk-press")) == "Microphone: Talking", "osd talking")
assert(State.osd(run("mode"), run("mode", "mute")) == "Microphone: Muted", "osd mute")
assert(State.osd(run(), run("mute")) == nil, "osd no change")
assert(State.osd(run("mode", "mute"), run("mode", "mute", "mute")) == "Microphone: LIVE", "osd unmute into live")

local pw = dofile(repo .. "/home/noctalia/plugins/voice/lib/pw.luau")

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
  node(7, "easyeffects_sink", "Audio/Sink"),
  node(8, "sink-sunshine-stereo", "Audio/Sink"),
  node(16, "spotifast.soloist.processing", "Audio/Sink"),
  node(9, "alsa_input.usb-Fuxi-H3-00.mono-fallback", "Audio/Source"),
  node(10, "bluez_input.E6:81:6E:2F:B8:0B", "Audio/Source"),
  node(11, "voice.mic", "Audio/Source"),
  node(12, "easyeffects_source", "Audio/Source/Virtual"),
  node(13, "alsa_input.pci.monitor", "Audio/Source"),
  node(14, "Discord", "Stream/Input/Audio", { ["application.name"] = "Discord" }),
  node(18, "voice-meter", "Stream/Input/Audio", { ["application.name"] = "voice-meter" }),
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

local sources = pw.sourceChoices(audio)
assert(#sources == 1 and sources[1].name == "alsa_input.usb-Fuxi-H3-00.mono-fallback", "sourceChoices")
assert(#audio.channels == 4 and audio.channels[1].name == "voice.game", "channels in order")

assert(pw.displayName("spotifast.soloist.da8eb426") == "Spotifast", "hash id")
assert(pw.displayName("com.discordapp.Discord") == "Discord", "reverse dns")
assert(pw.displayName("org.mozilla.firefox") == "Firefox", "reverse dns lower")
assert(pw.displayName("jellyfin-desktop") == "Jellyfin Desktop", "dashed")
assert(pw.displayName("WEBRTC VoiceEngine") == "WEBRTC VoiceEngine", "already human")
assert(pw.displayName("Discord") == "Discord", "plain")

local grouped = pw.groupApps({
  channels = audio.channels,
  apps = {
    { key = "a", label = "Overwatch", channel = "voice.game", ids = { 20 } },
    { key = "b", label = "Zen", channel = "voice.system", ids = { 21 } },
    { key = "c", label = "Mpv", channel = "alsa_output.usb-Fuxi-H3-00.analog-stereo", ids = { 22 } },
    { key = "d", label = "Idle", ids = { 23 } },
  },
})
assert(#grouped.groups == 4 and grouped.groups[1].channel.name == "voice.game", "groups keep channel order")
assert(#grouped.groups[1].apps == 1 and grouped.groups[1].apps[1].key == "a", "game holds overwatch")
assert(#grouped.groups[2].apps == 0, "chat empty")
assert(grouped.groups[4].apps[1].key == "b", "system holds zen")
assert(#grouped.other == 2, "device and unlinked apps go to other")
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
  { id = 35, type = "PipeWire:Interface:Node", info = { props = { ["node.name"] = "mpv",
    ["media.class"] = "Stream/Output/Audio", ["application.name"] = "mpv" },
    params = { Props = { { channelVolumes = { 0.125, 0.125 } } } } } },
  link(32, 30),
  link(31, 5),
  link(34, 6),
})
local byKey = {}
for _, a in ipairs(routed.apps) do
  byKey[a.key] = a
end
assert(#routed.apps == 3 and not byKey["spotifast.soloist.abc.output"], "a filter's output half is not an app")
assert(byKey.Spotify.channel == "voice.media", "an app playing into a filter takes the filter's channel")
assert(#byKey.Spotify.route == 1 and byKey.Spotify.route[1] == 31, "moving it moves the filter output")
assert(byKey.Zen.channel == "voice.system", "channel comes from the first linked stream")
assert(#byKey.Zen.route == 2, "moving an app moves every stream")
assert(math.abs(byKey.mpv.volume - 0.5) < 1e-9, "app volume uses the cubic scale wpctl and the sliders show")
assert(byKey.Zen.volume == 1, "app without Props plays at full volume")

local Mix = dofile(repo .. "/home/noctalia/plugins/voice/lib/mix.luau")

assert(Mix.dropKey("Zen\tvoice.game", "voice.game") == nil, "dropping an app on its own strip does nothing")
assert(Mix.dropKey("Zen\tvoice.game", "voice.chat") == "Zen", "dropping on another strip moves the app")
assert(Mix.dropKey("Zen\t", "voice.chat") == "Zen", "an app outside every channel can be dropped in")

local function near(a, b)
  return math.abs(a - b) < 1e-9
end
local g, c = Mix.balanced(0.8, 0.6, 0)
assert(near(g, 0.8) and near(c, 0.6), "centered balance keeps both faders")
g, c = Mix.balanced(0.8, 0.6, 1)
assert(near(g, 0) and near(c, 0.6), "full chat side silences game only")
g, c = Mix.balanced(0.8, 0.6, -0.5)
assert(near(g, 0.8) and near(c, 0.3), "half game side halves chat")
g, c = Mix.balanced(0.8, 0.6, 3)
assert(near(g, 0) and near(c, 0.6), "balance past the end is clamped")
