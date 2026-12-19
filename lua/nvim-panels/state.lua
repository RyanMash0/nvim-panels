---@class nvim-panels.state
local M = {}

local constants = require('nvim-panels.constants')

M.active = false
M.opened = false
M.equalalways = vim.o.equalalways
M.wins = {
	main = constants.NOID,
	last = constants.NOID,
}
M.editor_wins = {}
M.height_ratio = 1
M.width_ratio = 1
M.guicursor = vim.o.guicursor

function M.to_table()
	return {
		active = M.active,
		opened = M.opened,
		equalalways = M.equalalways,
		wins = M.wins,
		editor_wins = M.editor_wins,
		height_ratio = M.height_ratio,
		width_ratio = M.width_ratio,
		guicursor = M.guicursor,
	}
end

function M.load_table(t)
	M.active = t.active
	M.opened = t.opened
	M.equalalways = t.equalalways
	M.wins = t.wins
	M.editor_wins = t.editor_wins
	M.height_ratio = t.height_ratio
	M.width_ratio = t.width_ratio
	M.guicursor = t.guicursor
end

return M
