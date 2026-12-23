local M = {}

M.peer = "arch"

function M.setup()
  hl.on("hyprland.start", function()
    hl.exec_cmd("discord --start-minimized")
    hl.exec_cmd("steam -silent")
    hl.exec_cmd("openrgb --startminimized --profile OFF")
    hl.exec_cmd("flatpak run io.github.raphael_soares.seedfast --start-hidden")
    hl.exec_cmd("flatpak run com.dec05eba.gpu_screen_recorder gsr-ui")
  end)

  -- The bar sits at the bottom here, so the run prompt goes above it.
  hl.window_rule({
    name = "move-hyprland-run",
    match = { class = "hyprland-run" },
    move = "20 monitor_h-180",
    float = true,
  })
end

return M
