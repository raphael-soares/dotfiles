--!nonstrict
local rows = {}

local glyphs = {
  headphones = "headphones",
  bluetooth = "bluetooth",
  monitor = "device-tv",
  speakers = "device-speaker",
  mic = "microphone",
}

function rows.deviceGlyph(kind)
  return glyphs[kind] or "device-speaker"
end

function rows.caption(text)
  return ui.label({ text = string.upper(text), fontSize = 11, fontWeight = "bold", color = "on_surface_variant" })
end

local function check(selected)
  return ui.glyph({ name = "check", size = 16, color = "primary", opacity = selected and 1 or 0 })
end

function rows.device(opts)
  return ui.row({ key = opts.key, gap = 10, align = "center", paddingV = 2, onClick = opts.onClick }, {
    ui.row({ width = 28, height = 28, align = "center", justify = "center", radius = 14,
      fill = opts.selected and "primary" or "surface_container_high" }, {
      ui.glyph({ name = opts.glyph, size = 16, color = opts.selected and "on_primary" or "on_surface" }),
    }),
    ui.label({ text = opts.label, flexGrow = 1, maxLines = 1 }),
    check(opts.selected),
  })
end

function rows.action(opts)
  local children = { ui.label({ text = opts.label, flexGrow = 1, maxLines = 1 }) }
  if opts.shortcut then
    table.insert(children, ui.label({ text = opts.shortcut, color = "on_surface_variant", fontSize = 12 }))
  end
  if opts.trailing then
    table.insert(children, opts.trailing)
  elseif opts.selected ~= nil then
    table.insert(children, check(opts.selected))
  end
  return ui.row({ key = opts.key, gap = 10, align = "center", paddingV = 4, onClick = opts.onClick }, children)
end

return rows
