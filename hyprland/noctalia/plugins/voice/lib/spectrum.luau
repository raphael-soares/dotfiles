--!nonstrict
-- Cava-style bars of the processed mic (easyeffects_source, before the Push to Talk mute),
-- so the voice shows while checking the mic even when nobody hears it.
local spectrum = {}

local RATE = 16000
local N = 512
local BANDS = 32
local LOW, HIGH = 60, 7000
local FLOOR_DB = -75
local FALL = 0.035

local window = {}
for i = 0, N - 1 do
  window[i + 1] = 0.5 - 0.5 * math.cos(2 * math.pi * i / (N - 1))
end

-- Each band probes three frequencies across its range with Goertzel and keeps the loudest,
-- which is enough for bars and far cheaper than a full FFT in Luau.
local coeffs = {}
for b = 1, BANDS do
  local lo = LOW * (HIGH / LOW) ^ ((b - 1) / BANDS)
  local hi = LOW * (HIGH / LOW) ^ (b / BANDS)
  local c = {}
  for k = 0, 2 do
    local f = lo + (hi - lo) * (k + 0.5) / 3
    c[k + 1] = 2 * math.cos(2 * math.pi * f / RATE)
  end
  coeffs[b] = c
end

local function power(samples, coeff)
  local s1, s2 = 0, 0
  for i = 1, N do
    local s = samples[i] + coeff * s1 - s2
    s2 = s1
    s1 = s
  end
  return s1 * s1 + s2 * s2 - coeff * s1 * s2
end

function spectrum.new(client, onFrame)
  local on = false
  local self = { bars = table.create(BANDS, 0) }

  function self.start()
    if on then
      return
    end
    on = true
    noctalia.runStream("parec --client-name=" .. client .. " -d easyeffects_source --raw --format=s16le"
      .. " --channels=1 --rate=" .. RATE .. " --latency-msec=30 | od -An -td2 -w" .. (N * 2) .. " -v", function(line)
      if not on then
        return
      end
      local samples, i = table.create(N, 0), 0
      for v in string.gmatch(line, "%-?%d+") do
        i += 1
        if i > N then
          break
        end
        samples[i] = tonumber(v) / 32768 * window[i]
      end
      if i < N then
        return
      end
      local norm = (N / 4) ^ 2
      for b = 1, BANDS do
        local p = 0
        for _, c in ipairs(coeffs[b]) do
          p = math.max(p, power(samples, c))
        end
        local db = 10 * math.log10(p / norm + 1e-12)
        local v = math.clamp((db - FLOOR_DB) / -FLOOR_DB, 0, 1)
        self.bars[b] = math.max(v, self.bars[b] - FALL)
      end
      onFrame()
    end)
  end

  function self.stop()
    on = false
    self.bars = table.create(BANDS, 0)
    noctalia.runAsync({ "pkill", "-f", "client-name=" .. client })
  end

  return self
end

return spectrum
