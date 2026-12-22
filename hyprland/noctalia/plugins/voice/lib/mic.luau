-- Plain Lua subset on purpose: tests/voice.sh runs this file with stock Lua.
local mic = {}

mic.FILTER_IN = "voice.mic.filter.in"
mic.FILTER_OUT = "voice.mic.filter"

-- The picked mic while it is plugged in, else the first USB mic, else any mic.
function mic.pickInput(serials, choices, picked)
  if picked and serials[picked] then
    return picked
  end
  local name = nil
  for _, s in ipairs(choices) do
    if not name or (s.name:find("usb") and not name:find("usb")) then
      name = s.name
    end
  end
  return name
end

function mic.parseTreatment(text)
  return not (type(text) == "string" and text:match("^%s*(.-)%s*$") == "off")
end

-- Without the filter (its LADSPA plugin missing) Mic carries the raw mic, so the voice never drops.
function mic.route(serials, choices, picked, treatment)
  local input = mic.pickInput(serials, choices, picked)
  local status = "off"
  if treatment then
    status = serials[mic.FILTER_OUT] and "on" or "unavailable"
  end
  return { input = input, micIn = status == "on" and mic.FILTER_OUT or input, status = status }
end

-- Node id to the serial of the node linked into it. WirePlumber can keep a target.object in the
-- metadata yet stay linked to the default mic (the target appeared after the stream, as after a
-- PipeWire restart), so the links, not the metadata, tell whether a stream needs pointing.
function mic.feeds(dump)
  local serials = {}
  for _, o in ipairs(dump) do
    if o.type == "PipeWire:Interface:Node" and o.info and o.info.props then
      serials[o.id] = o.info.props["object.serial"]
    end
  end
  local out = {}
  for _, o in ipairs(dump) do
    if o.type == "PipeWire:Interface:Link" and o.info then
      out[o.info["input-node-id"]] = serials[o.info["output-node-id"]]
    end
  end
  return out
end

return mic
