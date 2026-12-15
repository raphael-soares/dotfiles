--!nonstrict
local rows = {}

local glyphs = {
  headphones = "headphones",
  bluetooth = "bluetooth",
  monitor = "device-tv",
  speakers = "device-speaker",
  mic = "microphone",
}

local channelGlyphs = {
  ["voice.game"] = "device-gamepad-2",
  ["voice.chat"] = "messages",
  ["voice.media"] = "music",
  ["voice.system"] = "device-desktop",
}

function rows.channelGlyph(name)
  return channelGlyphs[name] or "volume"
end

function rows.deviceGlyph(kind)
  return glyphs[kind] or "device-speaker"
end

function rows.panelTitle(text)
  return ui.label({ text = text, fontSize = 15, fontWeight = "bold", color = "primary" })
end

function rows.section(opts, children)
  local head = { ui.column({ gap = 0, flexGrow = 1 }, {
    ui.label({ text = opts.title, fontWeight = "bold" }),
  }) }
  if opts.trailing then
    table.insert(head, opts.trailing)
  end
  local body = { ui.row({ gap = 8, align = "center", minHeight = 28 }, head) }
  for _, c in ipairs(children) do
    table.insert(body, c)
  end
  return rows.card(opts.key, body)
end

-- Noctalia paints selects in surface_container, so cards use the next tone up to keep them visible.
function rows.card(key, children, border)
  return ui.column({ key = key, gap = 6, padding = 12, radius = 12, fill = "surface_container_high",
    border = border or "outline_variant", borderWidth = 1 }, children)
end

function rows.page(header, sections)
  local out = { header }
  for _, section in ipairs(sections) do
    table.insert(out, section)
  end
  return out
end

function rows.item(opts, children)
  return ui.row({ key = opts.key, gap = 10, align = "center", paddingV = 2, onClick = opts.onClick }, children)
end

function rows.picker(opts)
  local children = {}
  if opts.glyph then
    table.insert(children, ui.glyph({ name = opts.glyph, size = 16, color = "on_surface_variant" }))
  end
  if opts.label then
    table.insert(children, ui.label({ text = opts.label, flexGrow = 1, maxLines = 1 }))
  end
  table.insert(children, ui.select({ options = opts.options, selectedIndex = opts.selectedIndex,
    placeholder = opts.placeholder, controlSize = "sm", width = opts.width, flexGrow = opts.width and 0 or 1,
    onChange = opts.onChange }))
  return rows.item(opts, children)
end

function rows.percent(v)
  return string.format("%d%%", math.floor(v * 100 + 0.5))
end

-- Audio volume pattern: what the slider controls is an icon on its left, never a title.
function rows.volume(opts)
  return ui.row({ key = opts.key, gap = 10, align = "center" }, {
    opts.icon or ui.glyph({ name = opts.glyph, size = 18, color = "on_surface_variant", tooltip = opts.tooltip }),
    ui.slider({ min = 0, max = 1, step = 0.01, value = math.min(opts.value, 1), flexGrow = 1,
      onChange = function(v) opts.onChange(tonumber(v)) end }),
    ui.row({ width = 44, justify = "end" }, { ui.label({ text = rows.percent(opts.value), fontWeight = "bold" }) }),
  })
end

return rows
