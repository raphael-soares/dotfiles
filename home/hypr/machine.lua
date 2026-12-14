local M = {}

M.peer = "arch"

function M.setup()
  hl.on("hyprland.start", function()
    hl.exec_cmd("discord --start-minimized")
    hl.exec_cmd("steam -silent")
    hl.exec_cmd("openrgb --startminimized --profile OFF")
    hl.exec_cmd("qbittorrent --no-splash")
    hl.exec_cmd("flatpak run com.dec05eba.gpu_screen_recorder gsr-ui")
  end)

  local voice = "noctalia msg plugin raphael/voice:core all "
  hl.bind("ALT + F1", hl.dsp.exec_cmd(voice .. "talk-press"), { non_consuming = true })
  hl.bind("ALT + F1", hl.dsp.exec_cmd(voice .. "talk-release"), { release = true, non_consuming = true })
  -- ALT can come up before F1; releasing it must also close the mic.
  hl.bind("ALT + Alt_L", hl.dsp.exec_cmd(voice .. "talk-release"), { release = true, non_consuming = true })
  hl.bind("ALT + F2", hl.dsp.exec_cmd(voice .. "mute"))
  hl.bind("ALT + F3", hl.dsp.exec_cmd(voice .. "mode"))
end

return M
