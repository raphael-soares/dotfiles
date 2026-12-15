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
	local rows = {}
	local function row(key, glyph, label, action)
		table.insert(rows, ui.button({ key = key, text = label, glyph = glyph, contentAlign = "start", controlSize = "lg",
			onClick = function() run(action) end }))
	end
	if s == "viewing" then
		local visible = noctalia.fileExists(DIR .. "shown")
		row("show", visible and "eye-off" or "eye", text(visible and "panel.hide" or "panel.show"), "show")
	end
	if s ~= "idle" then
		row("swap", "arrows-exchange", tr("panel.swap"), "swap")
		row("stop", "plug-connected-x", tr("panel.stop"), "stop")
	end
	panel.render(ui.column({ gap = 8, padding = 4 }, {
		layout.header(peer()),
		ui.column({ gap = 8 }, rows),
	}))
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
