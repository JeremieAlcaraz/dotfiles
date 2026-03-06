local state_file = (os.getenv("YAZI_RAYCAST_STATE_FILE") or (os.getenv("HOME") .. "/.config/yazi/raycast-file-actions.json"))

local json_escape = function(value)
	value = value:gsub("\\", "\\\\")
	value = value:gsub('"', '\\"')
	value = value:gsub("\b", "\\b")
	value = value:gsub("\f", "\\f")
	value = value:gsub("\n", "\\n")
	value = value:gsub("\r", "\\r")
	value = value:gsub("\t", "\\t")
	return value
end

local quote = function(value) return '"' .. json_escape(value) .. '"' end

local snapshot = ya.sync(function()
	local hovered = cx.active.current.hovered
	local selected = {}

	for _, url in pairs(cx.active.selected) do
		selected[#selected + 1] = tostring(url)
	end

	return {
		hovered = hovered and tostring(hovered.url) or nil,
		selected = selected,
	}
end)

local subscribe = ya.sync(function(self)
	ps.unsub("cd")
	ps.unsub("hover")
	ps.unsub("tab")

	local sync = function() ya.mgr_emit("plugin", { self._id, "sync" }) end

	ps.sub("cd", sync)
	ps.sub("hover", sync)
	ps.sub("tab", sync)
end)

local function write_state()
	local current = snapshot()
	local parts = { "{", '"selectedFiles":[' }

	for index, file in ipairs(current.selected) do
		if index > 1 then
			parts[#parts + 1] = ","
		end
		parts[#parts + 1] = quote(file)
	end

	parts[#parts + 1] = "]"
	parts[#parts + 1] = ',"hoveredFile":'
	parts[#parts + 1] = current.hovered and quote(current.hovered) or "null"
	parts[#parts + 1] = ',"updatedAt":'
	parts[#parts + 1] = quote(os.date("!%Y-%m-%dT%H:%M:%SZ"))
	parts[#parts + 1] = "}"

	local file, err = io.open(state_file, "w")
	if not file then
		return ya.notify({
			title = "Raycast State",
			content = "Failed to write state file: " .. tostring(err),
			level = "error",
			timeout = 3,
		})
	end

	file:write(table.concat(parts))
	file:close()
end

local M = {}

function M:setup()
	subscribe(self)
	ya.mgr_emit("plugin", { self._id, "sync" })
end

function M:entry(job)
	if job.args[1] == "sync" then
		write_state()
	end
end

return M
