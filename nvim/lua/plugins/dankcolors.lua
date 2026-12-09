return {
	{
		"RRethy/base16-nvim",
		priority = 1000,
		config = function()
			require('base16-colorscheme').setup({
				base00 = '#10140f',
				base01 = '#10140f',
				base02 = '#686c69',
				base03 = '#686c69',
				base04 = '#212321',
				base05 = '#babfba',
				base06 = '#babfba',
				base07 = '#babfba',
				base08 = '#a65b42',
				base09 = '#a65b42',
				base0A = '#2b8f30',
				base0B = '#2c8c2a',
				base0C = '#6fa271',
				base0D = '#2b8f30',
				base0E = '#b0ddb2',
				base0F = '#b0ddb2',
			})

			vim.api.nvim_set_hl(0, 'Visual', {
				bg = '#686c69',
				fg = '#babfba',
				bold = true
			})
			vim.api.nvim_set_hl(0, 'Statusline', {
				bg = '#2b8f30',
				fg = '#10140f',
			})
			vim.api.nvim_set_hl(0, 'LineNr', { fg = '#686c69' })
			vim.api.nvim_set_hl(0, 'CursorLineNr', { fg = '#6fa271', bold = true })

			vim.api.nvim_set_hl(0, 'Statement', {
				fg = '#b0ddb2',
				bold = true
			})
			vim.api.nvim_set_hl(0, 'Keyword', { link = 'Statement' })
			vim.api.nvim_set_hl(0, 'Repeat', { link = 'Statement' })
			vim.api.nvim_set_hl(0, 'Conditional', { link = 'Statement' })

			vim.api.nvim_set_hl(0, 'Function', {
				fg = '#2b8f30',
				bold = true
			})
			vim.api.nvim_set_hl(0, 'Macro', {
				fg = '#2b8f30',
				italic = true
			})
			vim.api.nvim_set_hl(0, '@function.macro', { link = 'Macro' })

			vim.api.nvim_set_hl(0, 'Type', {
				fg = '#6fa271',
				bold = true,
				italic = true
			})
			vim.api.nvim_set_hl(0, 'Structure', { link = 'Type' })

			vim.api.nvim_set_hl(0, 'String', {
				fg = '#2c8c2a',
				italic = true
			})

			vim.api.nvim_set_hl(0, 'Operator', { fg = '#212321' })
			vim.api.nvim_set_hl(0, 'Delimiter', { fg = '#212321' })
			vim.api.nvim_set_hl(0, '@punctuation.bracket', { link = 'Delimiter' })
			vim.api.nvim_set_hl(0, '@punctuation.delimiter', { link = 'Delimiter' })

			vim.api.nvim_set_hl(0, 'Comment', {
				fg = '#686c69',
				italic = true
			})

			local current_file_path = vim.fn.stdpath("config") .. "/lua/plugins/dankcolors.lua"
			if not _G._matugen_theme_watcher then
				local uv = vim.uv or vim.loop
				_G._matugen_theme_watcher = uv.new_fs_event()
				_G._matugen_theme_watcher:start(current_file_path, {}, vim.schedule_wrap(function()
					local new_spec = dofile(current_file_path)
					if new_spec and new_spec[1] and new_spec[1].config then
						new_spec[1].config()
						print("Theme reload")
					end
				end))
			end
		end
	}
}
