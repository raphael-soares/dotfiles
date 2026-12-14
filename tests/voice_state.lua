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

expect(run(), "PTT", false, "initial")
expect(run("talk-press"), "Talking", true, "press in PTT")
expect(run("talk-press", "talk-release"), "PTT", false, "release in PTT")

expect(run("mute"), "Muted · PTT", false, "mute in PTT")
expect(run("mute", "talk-press"), "Muted · PTT", false, "press while muted")
expect(run("mute", "talk-release"), "Muted · PTT", false, "release while muted")

local mutedOpen = run("mode", "mute")
expect(mutedOpen, "Muted · Open", false, "mute in open")
assert(State.label(mutedOpen).returnLive == true, "Muted · Open must warn")
assert(State.label(run("mute")).returnLive == false, "Muted · PTT must not warn")
expect(run("mode", "mute", "mute"), "LIVE", true, "unmute returns to open")
expect(run("mute", "mute"), "PTT", false, "unmute returns to ptt")

expect(run("mute", "mode"), "Muted · Open", false, "mode while muted changes return mode")
expect(run("mute", "mode", "mute"), "LIVE", true, "unmute after mode while muted")

local s = run("talk-press", "mute")
expect(s, "Muted · PTT", false, "mute while talking")
assert(s.talking == false, "mute drops the hold")
expect(run("talk-press", "mute", "mute"), "PTT", false, "unmute after mute while talking")

expect(run("talk-press", "mode"), "LIVE", true, "mode while talking")
expect(run("talk-press", "mode", "talk-release"), "LIVE", true, "release after mode while talking")
expect(run("mode", "talk-press", "talk-release"), "LIVE", true, "press and release in open")
expect(run("mode", "mode"), "PTT", false, "mode back to ptt")

local function same(a, b)
  return a.mode == b.mode and a.muted == b.muted and a.talking == b.talking
end
assert(same(run("mode", "reset"), State.initial()), "reset from LIVE")
assert(same(run("mode", "mute", "reset"), State.initial()), "reset from Muted · Open")
assert(same(run("talk-press", "reset"), State.initial()), "reset while talking")

local base = State.initial()
assert(same(State.apply(base, "bogus"), base), "unknown event")
assert(same(base, State.initial()), "apply must not mutate its input")
State.apply(base, "mode")
assert(base.mode == "ptt", "apply must not mutate its input")

assert(State.osd(run(), run("talk-press")) == "Mic: Talking", "osd talking")
assert(State.osd(run("mute"), run("mute", "mode")) == "Mic: Muted · Open", "osd mode while muted")
assert(State.osd(run("mute"), run("mute", "talk-press")) == nil, "osd no change")
assert(State.osd(run("mode", "mute"), run("mode", "mute", "mute")) == "Mic: LIVE", "osd unmute into live")
