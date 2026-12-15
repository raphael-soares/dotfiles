-- Plain Lua subset on purpose: tests/voice.sh runs this file with stock Lua.
local State = {}

function State.initial()
  return { mode = "ptt", talking = false }
end

local function copy(s)
  return { mode = s.mode, talking = s.talking }
end

function State.apply(s, event)
  local n = copy(s)
  if event == "talk-press" then
    if n.mode == "ptt" then
      n.talking = true
    end
  elseif event == "talk-release" then
    n.talking = false
  elseif event == "mode" then
    n.mode = n.mode == "ptt" and "open" or "ptt"
    n.talking = false
  elseif event == "reset" then
    return State.initial()
  else
    return s
  end
  return n
end

function State.micOpen(s)
  return s.mode == "open" or s.talking
end

function State.label(s)
  if s.mode == "open" then
    return { text = "LIVE", tone = "live" }
  end
  if s.talking then
    return { text = "Talking", tone = "live" }
  end
  return { text = "Push to Talk", tone = "idle" }
end

function State.osd(prev, next)
  local text = State.label(next).text
  if text == State.label(prev).text then
    return nil
  end
  return "Microphone: " .. text
end

return State
