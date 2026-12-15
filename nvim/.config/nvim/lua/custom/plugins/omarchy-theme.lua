-- Colorscheme follows the Omarchy desktop theme -- see lua/custom/omarchy-theme.lua.
-- Priority 1000 + lazy = false so the colorscheme is set before mini.statusline
-- and the winbar resolve their colors from it.
local theme = require 'custom.omarchy-theme'

local specs = theme.specs()
table.insert(specs, {
  name = 'omarchy-theme',
  dir = vim.fn.stdpath 'config',
  lazy = false,
  priority = 1000,
  config = function()
    theme.apply()
    theme.watch()
  end,
})
return specs
