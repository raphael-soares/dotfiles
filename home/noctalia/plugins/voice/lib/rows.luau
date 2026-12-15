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

function rows.panelTitle(text)
  return ui.label({ text = text, fontSize = 15, fontWeight = "bold", color = "primary" })
end

function rows.card(opts, children)
  local head = { ui.column({ gap = 0, flexGrow = 1 }, {
    ui.label({ text = opts.title, fontSize = 15, fontWeight = "bold" }),
    opts.subtitle and ui.label({ text = opts.subtitle, fontSize = 12, color = "on_surface_variant", maxLines = 1 }) or nil,
  }) }
  if opts.trailing then
    table.insert(head, opts.trailing)
  end
  local body = { ui.row({ gap = 8, align = "center" }, head) }
  for _, c in ipairs(children) do
    table.insert(body, c)
  end
  return ui.column({ key = opts.key, gap = 8, padding = 12, radius = 12, fill = "surface_container",
    border = "outline_variant", borderWidth = 1 }, body)
end

function rows.item(opts, children)
  return ui.row({ key = opts.key, gap = 10, align = "center", paddingH = 10, paddingV = 8, radius = 10,
    fill = "surface_container_high", onClick = opts.onClick }, children)
end

local function check(selected)
  return ui.glyph({ name = "check", size = 16, color = "primary", opacity = selected and 1 or 0 })
end

function rows.device(opts)
  return rows.item(opts, {
    ui.glyph({ name = opts.glyph, size = 16, color = opts.selected and "primary" or "on_surface" }),
    ui.label({ text = opts.label, flexGrow = 1, maxLines = 1, fontWeight = opts.selected and "bold" or nil }),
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
  return rows.item(opts, children)
end

-- ui.select draws no frame of its own, so it gets the same raised fill as list items.
function rows.select(opts)
  local width = opts.width
  opts.width = nil
  opts.flexGrow = 1
  return ui.row({ key = opts.key, width = width, flexGrow = width and 0 or 1, padding = 1, radius = 10,
    fill = "surface_container_high", border = "outline", borderWidth = 1 }, { ui.select(opts) })
end

return rows
