-- Also bound inside the remote submap: there every other key goes to Moonlight, and the
-- volume keys would reach the streamed machine instead of the audio heard here.
return function(opts)
  hl.bind("XF86AudioRaiseVolume", hl.dsp.exec_cmd("noctalia msg volume-up"), opts)
  hl.bind("XF86AudioLowerVolume", hl.dsp.exec_cmd("noctalia msg volume-down"), opts)
  hl.bind("XF86AudioMute", hl.dsp.exec_cmd("noctalia msg volume-mute"), opts)
end
