local M = {}

local config = require('nvim-panels.config')
local constants = require('nvim-panels.constants')
local state = require('nvim-panels.state')
local ui = require('nvim-panels.ui')

local bufferbar = require('nvim-panels.bufferbar')

local nvim_version = vim.version()

M.open = ui.open
M.close = ui.close
M.hide = ui.hide
M.show = ui.show
M.toggle = ui.toggle
M.reset = ui.reset
M.hard_reset = ui.hard_reset

M.bufferbar_next = bufferbar.buffer_next
M.bufferbar_previous = bufferbar.buffer_previous

---
---@param position nvim-panels.position
function M.panel_toggle(position)
	local panel_confs = config.options.layout
	if not panel_confs[position] then return end

	panel_confs[position].hidden = not panel_confs[position].hidden

	M.reset()
end

---
---@param position1 nvim-panels.position
---@param position2 nvim-panels.position
function M.panel_swap(position1, position2)
	local panel_confs = config.options.layout
	if not panel_confs[position1] or not panel_confs[position2] then return end

	local tmp_module1 = panel_confs[position1].module
	local tmp_module2 = panel_confs[position2].module

	panel_confs[position1].module = tmp_module2
	panel_confs[position2].module = tmp_module1

	M.reset()
end

---
---@param position nvim-panels.position
---@param size integer
function M.panel_resize(position, size)
	local panel_confs = config.options.layout
	if not panel_confs[position] then return end

	if panel_confs[position].width then
		panel_confs[position].width = size
	elseif panel_confs[position].height then
		panel_confs[position].height = size
	end

	M.reset()
end

---
---@param opts nvim-panels.options
function M.setup(opts)
	config.setup(opts)
	require('nvim-panels.state').wins.main = vim.api.nvim_get_current_win()
end

vim.api.nvim_create_augroup('Panels', { clear = true })
vim.api.nvim_create_autocmd('WinEnter', {
	group = 'Panels',
	callback = function(args)
		local utils = require('nvim-panels.utils')
		local win = vim.api.nvim_get_current_win()
		local buf = args.buf
		local check_id = not constants.ui2_buffers[buf]
		local check_type = utils.check_buf_type(buf)
		if not utils.is_plugin_win(win) and check_id and check_type then
			state.wins.last = win
		end
	end,
})

vim.api.nvim_create_autocmd('TextChanged', {
	group = 'Panels',
	callback = function(args)
		if vim.bo[args.buf].filetype ~= 'netrw' or not state.active then
			return
		end
		local utils = require('nvim-panels.utils')
		local win = vim.api.nvim_get_current_win()
		if utils.is_plugin_win(win) then
			local win_to_pos = utils.get_win_to_position()
			ui.module_buf_reload(win_to_pos[win])
		end
	end
})

vim.api.nvim_create_autocmd('WinResized', {
	group = 'Panels',
	callback = function(args)
		if not state.active then return end
		local utils = require('nvim-panels.utils')
		local win = tonumber(args.match) or constants.NOID
		if utils.is_plugin_win(win) then
			local win_to_pos = utils.get_win_to_position()
			local pos = win_to_pos[win]
			local module = config.options.layout[pos].module()
			module.get_ui().render()
		end
	end
})

if nvim_version.major == 0 and nvim_version.minor < 13 then return M end

local timer = vim.uv.new_timer()
local active

vim.api.nvim_create_autocmd('SessionWritePre', {
	group = 'Panels',
	callback = function()
		active = state.active
		ui.hide()
	end,
})

local function serialize(t, indent)
  if type(t) ~= 'table' then
    return type(t) == 'string' and string.format('%q', t) or tostring(t)
  end

	if not indent then indent = 0 end

	local offset = string.rep('\t', indent)
  local parts = {}
	local sk, sv, entry
  for k, v in pairs(t) do
		sk = serialize(k, indent + 1)
		sv = serialize(v, indent + 1)
		entry = offset .. '\t[' .. sk .. '] = ' .. sv
    table.insert(parts, entry)
  end

	if #parts == 0 then return '{}' end

  return '{\n' .. table.concat(parts, ',\n') .. '\n' .. offset .. '}'
end

local write_session = function()
	local session_name = vim.fs.basename(vim.v.this_session)
	session_name = session_name:match('^(.*)%.[^.]+$')
	local session = vim.fs.dirname(vim.v.this_session)
	session = vim.fs.joinpath(session, session_name .. '-panels.lua')

	local left = config.options.layout.left.module()
	local right = config.options.layout.right.module()
	local top = config.options.layout.top.module()
	local bottom = config.options.layout.bottom.module()

	local states = {
		main = state.to_table(),
		left = left and left.get_state().to_table(),
		right = right and right.get_state().to_table(),
		top = top and top.get_state().to_table(),
		bottom = bottom and bottom.get_state().to_table(),
	}

	local content = serialize(states)
	content = 'return ' .. content

	if active then ui.show() end
	vim.fn.writefile(vim.split(content, '\n'), session)
end

vim.api.nvim_create_autocmd('SessionWritePost', {
	group = 'Panels',
	callback = function()
		vim.schedule(write_session)
	end
})

local load_session = function()
	local session_name = vim.fs.basename(vim.v.this_session)
	session_name = session_name:match('^(.*)%.[^.]+$')
	local session = vim.fs.dirname(vim.v.this_session)
	session = vim.fs.joinpath(session, session_name .. '-panels.lua')

	if not vim.uv.fs_stat(session) then
		return
	end

	local modules = {
		left = config.options.layout.left.module(),
		right = config.options.layout.right.module(),
		top = config.options.layout.top.module(),
		bottom = config.options.layout.bottom.module(),
	}

	local states = dofile(session)

	state.load_table(states.main)
	for key, m in pairs(modules) do
		if m then
			m.get_state().load_table(states[key])
		end
	end

	if state.opened then ui.open() end
end

vim.api.nvim_create_autocmd('SessionLoadPost', {
	group = 'Panels',
	callback = function()
		if timer and not timer:is_active() then
			timer:start(100, 0, vim.schedule_wrap(load_session))
		elseif timer then
			return
		end
	end,
})

return M
