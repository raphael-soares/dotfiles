-- runner prefixes the noctalia command: the remote submap passes "remote-control", so while
-- the other machine's screen is shown the volume keys change the volume over there.
return function(runner, opts)
  local prefix = runner and runner .. " " or ""
  hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd(prefix .. "noctalia msg volume-up"), opts)
  hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd(prefix .. "noctalia msg volume-down"), opts)
  hl.bind("XF86AudioMute", hl.dsp.exec_cmd(prefix .. "noctalia msg volume-mute"), opts)
end
