--!nonstrict
-- Panel building blocks shared by every plugin here. Each plugin reaches this file
-- through a lib/layout.luau symlink, since require cannot leave the plugin folder by name.
local layout = {}

function layout.title(text)
  return ui.label({ text = text, fontSize = 15, fontWeight = "bold", color = "primary" })
end

function layout.header(text, trailing)
  local children = { ui.column({ flexGrow = 1 }, { layout.title(text) }) }
  if trailing then
    table.insert(children, trailing)
  end
  return ui.row({ key = "head", align = "center", minHeight = 28 }, children)
end

-- Noctalia paints selects in surface_container, so cards use the next tone up to keep them visible.
function layout.card(key, children, border)
  return ui.column({ key = key, gap = 6, padding = 12, radius = 12, fill = "surface_container_high",
    border = border or "outline_variant", borderWidth = 1 }, children)
end

function layout.section(opts, children)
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
  return layout.card(opts.key, body)
end

function layout.item(opts, children)
  return ui.row({ key = opts.key, gap = 10, align = "center", paddingV = 2, onClick = opts.onClick,
    tooltip = opts.tooltip }, children)
end

return layout
