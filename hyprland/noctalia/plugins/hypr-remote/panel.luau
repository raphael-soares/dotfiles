--!nonstrict
local layout = require("./lib/layout.luau")

local tr = noctalia.tr
local DIR = noctalia.getenv("XDG_RUNTIME_DIR") .. "/remote/"

local function side(): string
	if noctalia.fileExists(DIR .. "serving") then
		return "serving"
	elseif noctalia.fileExists(DIR .. "viewing") then
		return "viewing"
	end
	return "idle"
end

local function peer(): string
	local name = noctalia.readFile(DIR .. "peer")
	return type(name) == "string" and noctalia.string.trim(name) or "?"
end

local function text(key: string): string
	return (string.gsub(tr(key), "{peer}", peer()))
end

local function run(action: string)
	panel.close()
	noctalia.runAsync({ "remote-control", action }, function(result)
		if not result or result.exitCode ~= 0 then
			local detail = result and noctalia.string.trim((result.stderr or "") .. (result.stdout or "")) or ""
			noctalia.notifyError(tr("notify.title"), detail)
		end
	end, 20000)
end

local shown = ""

local function state(): string
	return side() .. (noctalia.fileExists(DIR .. "shown") and "+" or "")
end

local function render()
	local s = side()
	shown = state()
	local body = {}
	if s ~= "idle" then
		local buttons = {}
		if s == "viewing" then
			local visible = noctalia.fileExists(DIR .. "shown")
			table.insert(buttons, ui.button({ text = tr(visible and "panel.hide" or "panel.show"),
				glyph = visible and "eye-off" or "eye", flexGrow = 1, onClick = function() run("show") end }))
		end
		table.insert(buttons, ui.button({ text = tr("panel.swap"), glyph = "arrows-exchange", flexGrow = 1,
			onClick = function() run("swap") end }))
		body = { layout.section({ key = "stream", title = text(s == "serving" and "panel.watching" or "panel.showing"),
			trailing = ui.button({ glyph = "plug-connected-x", controlSize = "sm", variant = "ghost", tooltip = tr("panel.stop"),
				onClick = function() run("stop") end }) }, { ui.row({ gap = 8 }, buttons) }) }
	end
	local children = { layout.header(tr("panel.title")) }
	for _, c in ipairs(body) do
		table.insert(children, c)
	end
	panel.render(ui.column({ gap = 12, padding = 4 }, children))
end

function onOpen(_context)
	panel.setWantsSecondTicks(true)
	render()
end

function update()
	if state() ~= shown then
		render()
	end
end
