-- Plain Lua subset on purpose: tests/voice.sh runs this file with stock Lua.
local mix = {}

-- Drag payload is "<app key>\t<current channel>"; nil means nothing to do.
function mix.dropKey(payload, channel)
  local key, from = string.match(payload, "^(.-)\t(.*)$")
  if not key or from == channel then
    return nil
  end
  return key
end

-- balance runs from -1 (all Game) to 1 (all Chat); the far side fades out.
function mix.balanced(game, chat, balance)
  local b = math.max(-1, math.min(1, balance))
  if b > 0 then
    return game * (1 - b), chat
  end
  return game, chat * (1 + b)
end

return mix
