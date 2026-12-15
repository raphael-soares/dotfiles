--!nonstrict
-- Peak level of voice.mic while a panel is open. Each panel passes its own client name,
-- because runStream returns no handle and the stream is stopped by that name.
local meter = {}

function meter.new(client, onLevel)
  local on = false
  local self = { level = 0 }

  function self.start()
    if on then
      return
    end
    on = true
    noctalia.runStream("parec --client-name=" .. client .. " -d voice.mic --raw --format=s16le --channels=1"
      .. " --rate=8000 --latency-msec=50 | od -An -td2 -w800 -v", function(line)
      if not on then
        return
      end
      local peak = 0
      for v in string.gmatch(line, "%-?%d+") do
        local a = math.abs(tonumber(v))
        if a > peak then
          peak = a
        end
      end
      self.level = math.min(1, peak / 32768)
      onLevel()
    end)
  end

  function self.stop()
    on = false
    self.level = 0
    noctalia.runAsync({ "pkill", "-f", "client-name=" .. client })
  end

  return self
end

return meter
