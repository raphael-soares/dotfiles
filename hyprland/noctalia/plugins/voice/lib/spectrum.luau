--!nonstrict
-- Cava bars of the picked physical mic, before the Push to Talk mute,
-- so the voice shows while checking the mic even when nobody hears it.
-- The FFT runs in cava: in Luau it overran noctalia's callback CPU budget under load,
-- and noctalia then disabled the whole panel.
local spectrum = {}

local BANDS = 32
local MAX = 1000
local CONFIG = "[general]\nbars = " .. BANDS .. "\nframerate = 25\nlower_cutoff_freq = 60\nhigher_cutoff_freq = 7000\n"
  .. "[input]\nmethod = pulse\nsource = %s\n"
  .. "[output]\nmethod = raw\nraw_target = /dev/stdout\ndata_format = ascii\nascii_max_range = " .. MAX
  .. "\nbar_delimiter = 59\nframe_delimiter = 10\nchannels = mono\n"

-- Each client gets its own config file, whose path is how stop() finds its cava.
function spectrum.new(client, onFrame)
  local dir = noctalia.expandPath("~/.local/state/voice")
  local config = dir .. "/" .. client .. ".cava"
  local on = false
  local self = { bars = table.create(BANDS, 0) }

  function self.start(source)
    if on or not source then
      return
    end
    on = true
    noctalia.mkdirAll(dir)
    noctalia.writeFile(config, string.format(CONFIG, source))
    noctalia.runStream("exec cava -p " .. config, function(line)
      if not on then
        return
      end
      local b = 0
      for v in string.gmatch(line, "%d+") do
        b += 1
        if b > BANDS then
          break
        end
        self.bars[b] = tonumber(v) / MAX
      end
      onFrame()
    end)
  end

  function self.stop(done)
    on = false
    self.bars = table.create(BANDS, 0)
    noctalia.runAsync({ "pkill", "-f", "cava -p " .. config }, done)
  end

  -- Starts only after the old cava is gone, since pkill would also match the new one.
  function self.restart(source)
    self.stop(function()
      self.start(source)
    end)
  end

  return self
end

return spectrum
