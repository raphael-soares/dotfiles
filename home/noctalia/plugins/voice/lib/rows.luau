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

function rows.section(opts, children)
  local head = { ui.column({ gap = 0, flexGrow = 1 }, {
    ui.label({ text = opts.title, fontWeight = "bold" }),
    opts.subtitle and ui.label({ text = opts.subtitle, fontSize = 12, color = "on_surface_variant", maxLines = 1 }) or nil,
  }) }
  if opts.trailing then
    table.insert(head, opts.trailing)
  end
  local body = { ui.row({ gap = 8, align = "center", minHeight = 28 }, head) }
  for _, c in ipairs(children) do
    table.insert(body, c)
  end
  return ui.column({ key = opts.key, gap = 6 }, body)
end

-- Header, then sections split by separators: content sits on the panel itself, as in macOS menus.
function rows.page(header, sections)
  local out = { header }
  for i, section in ipairs(sections) do
    if i > 1 then
      table.insert(out, ui.separator({}))
    end
    table.insert(out, section)
  end
  return out
end

function rows.item(opts, children)
  return ui.row({ key = opts.key, gap = 10, align = "center", paddingV = 2, onClick = opts.onClick }, children)
end

function rows.picker(opts)
  local children = { ui.glyph({ name = opts.glyph, size = 16, color = "on_surface_variant" }) }
  if opts.label then
    table.insert(children, ui.label({ text = opts.label, flexGrow = 1, maxLines = 1 }))
  end
  table.insert(children, ui.select({ options = opts.options, selectedIndex = opts.selectedIndex,
    placeholder = opts.placeholder, controlSize = "sm", width = opts.width, flexGrow = opts.width and 0 or 1,
    onChange = opts.onChange }))
  return rows.item(opts, children)
end

return rows
