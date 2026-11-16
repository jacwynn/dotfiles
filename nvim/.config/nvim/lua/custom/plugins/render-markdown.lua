-- Renders markdown in place in the same buffer -- headings, bullets,
-- checkboxes, code block borders/language icons, tables -- using the
-- markdown/markdown_inline Treesitter parsers already installed (see
-- init.lua). The cursor's own line always shows raw markdown so editing
-- still works normally; every other line shows the rendered version.
--
-- Icons come from mini.icons (see init.lua's mini.nvim setup) rather than
-- pulling in nvim-web-devicons as a second icon provider.
return {
  'MeanderingProgrammer/render-markdown.nvim',
  ft = { 'markdown' },
  dependencies = { 'nvim-treesitter/nvim-treesitter', 'nvim-mini/mini.nvim' },
  opts = {},
}
