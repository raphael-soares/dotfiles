local seq = 0

return function(event, arg1, arg2)
  seq = seq + 1
  noctalia.state.set("request", { n = noctalia.nowMs() * 1000 + seq % 1000, event = event, arg1 = arg1, arg2 = arg2 })
end
