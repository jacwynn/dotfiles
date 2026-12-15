-- Follow the active Omarchy desktop theme (Linux/Omarchy only).
--
-- `omarchy theme set` writes the theme's Neovim spec to
-- ~/.local/state/omarchy/current/theme/neovim.lua. That file is written for
-- LazyVim: a list of lazy.nvim plugin specs for the colorscheme plugin plus a
-- fake `{ "LazyVim/LazyVim", opts = { colorscheme = "..." } }` entry naming the
-- colorscheme. This config is kickstart, not LazyVim, so this module reads
-- that file itself instead:
--
--   * specs()  -- lazy.nvim specs for every theme plugin Omarchy ships (and
--                 the current/user themes), all lazy = true, so switching
--                 themes never needs a network install mid-session.
--   * apply()  -- loads the current theme's plugin, runs its setup (opts or
--                 config from the Omarchy spec), and sets the colorscheme.
--   * watch()  -- re-applies live when the theme changes: theme-set rewrites
--                 current/theme.generation *after* swapping the theme dir in.
--
-- Anywhere the Omarchy state file doesn't exist (e.g. macOS), apply() falls
-- back to FALLBACK and specs() returns nothing extra, so this is a no-op there.

local M = {}

local STATE_DIR = vim.fn.expand '~/.local/state/omarchy/current'
local THEME_FILE = STATE_DIR .. '/theme/neovim.lua'
local FALLBACK = 'tokyonight-night'

local function read_spec(path)
  if vim.fn.filereadable(path) == 0 then return nil end
  local ok, spec = pcall(dofile, path)
  if ok and type(spec) == 'table' then return spec end
  return nil
end

-- Split an Omarchy neovim.lua into its colorscheme plugin spec and colorscheme name.
local function parse(spec)
  local plugin_spec, colorscheme
  for _, s in ipairs(spec or {}) do
    if type(s) == 'table' and type(s[1]) == 'string' then
      if s[1] == 'LazyVim/LazyVim' then
        colorscheme = s.opts and s.opts.colorscheme
      elseif not plugin_spec then
        plugin_spec = s
      end
    end
  end
  return plugin_spec, colorscheme
end

local function plugin_name(s) return s.name or s[1]:match '[^/]+$' end

-- Install-only specs: no opts/config here (apply() runs those itself, so a
-- theme switch can re-run setup with the new theme's opts).
function M.specs()
  -- The template covers every theme generated from a colors.toml (stock themes
  -- without their own neovim.lua, and custom ones): all use aether.nvim.
  local files = { '/usr/share/omarchy/default/themed/neovim.lua.tpl' }
  vim.list_extend(files, vim.fn.glob('/usr/share/omarchy/themes/*/neovim.lua', false, true))
  vim.list_extend(files, vim.fn.glob(vim.fn.expand '~/.config/omarchy/themes/*/neovim.lua', false, true))
  table.insert(files, THEME_FILE)

  local out, seen = {}, {}
  for _, f in ipairs(files) do
    local s = parse(read_spec(f))
    if s and not seen[s[1]] then
      seen[s[1]] = true
      table.insert(out, {
        s[1],
        name = s.name,
        branch = s.branch,
        dependencies = s.dependencies,
        lazy = true,
        priority = 1000,
      })
    end
  end
  return out
end

local function set_colorscheme(name)
  vim.cmd 'highlight clear'
  if vim.g.syntax_on then vim.cmd 'syntax reset' end
  vim.o.background = 'dark' -- light schemes flip this themselves
  local ok = pcall(vim.cmd.colorscheme, name)
  if not ok and name ~= FALLBACK then
    vim.notify('Omarchy theme: colorscheme "' .. name .. '" failed, using ' .. FALLBACK, vim.log.levels.WARN)
    pcall(vim.cmd.colorscheme, FALLBACK)
  end
end

local applied -- last applied spec file contents, to skip no-op reloads

function M.apply()
  local spec = read_spec(THEME_FILE)
  local plugin_spec, colorscheme = parse(spec)
  if not colorscheme then return set_colorscheme(FALLBACK) end

  local fingerprint = vim.inspect(spec)
  if fingerprint == applied then return end
  applied = fingerprint

  if plugin_spec then
    local name = plugin_name(plugin_spec)
    local plugin = require('lazy.core.config').plugins[name]
    if not plugin then
      vim.notify('Omarchy theme: ' .. plugin_spec[1] .. ' is not installed yet -- restart Neovim to install it', vim.log.levels.WARN)
      return set_colorscheme(FALLBACK)
    end

    local has_setup = plugin_spec.opts ~= nil or type(plugin_spec.config) == 'function'
    -- An already-loaded plugin keeps its old setup() state in its Lua
    -- modules (e.g. two generated themes that both use aether.nvim with
    -- different palettes), so drop them to set it up fresh.
    if has_setup and plugin._.loaded then
      require('lazy.core.util').walkmods(plugin.dir .. '/lua', function(modname)
        package.loaded[modname] = nil
        package.preload[modname] = nil
      end)
    end
    require('lazy').load { plugins = { name } }

    if type(plugin_spec.config) == 'function' then
      pcall(plugin_spec.config, plugin, plugin_spec.opts or {})
    elseif plugin_spec.opts then
      local main = require('lazy.core.loader').get_main(plugin)
      if main then pcall(function() require(main).setup(plugin_spec.opts) end) end
    end
  end

  set_colorscheme(colorscheme)
end

function M.watch()
  if vim.fn.isdirectory(STATE_DIR) == 0 then return end
  local watcher = vim.uv.new_fs_event()
  local timer = vim.uv.new_timer()
  if not watcher or not timer then return end
  watcher:start(STATE_DIR, {}, function(err, fname)
    if err or fname ~= 'theme.generation' then return end
    -- Debounce: one theme switch can fire several events.
    timer:stop()
    timer:start(150, 0, vim.schedule_wrap(M.apply))
  end)
end

return M
