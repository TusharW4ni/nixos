-- theme.lua — "mux-black": pitch-black Neovim theme matching the Ghostty setup.
-- Base surface/selection/muted colors come from lib/theme.nix (injected into
-- vim.g.mux_palette via extraConfigLua in default.nix), so nvim stays in sync
-- with Ghostty, Waybar, Yazi, Hyprland, etc. The syntax accents below are the
-- Tokyo-Night-family colors already used by the mux statusline.
local p = vim.g.mux_palette
local accent = {
  blue = "#7aa2f7",
  cyan = "#7dcfff",
  green = "#9ece6a",
  purple = "#bb9af7",
  orange = "#ff9e64",
  yellow = "#e0af68",
}

-- No `hi clear`: plugin highlight groups (telescope, blink, snacks, gitsigns,
-- treesitter...) are set up in earlier config; we only override the groups
-- that make up the base UI + syntax palette.
vim.o.background = "dark"

local groups = {
  -- Base UI --------------------------------------------------------------
  Normal = { fg = p.fg, bg = p.bg },
  NormalNC = { fg = p.fg, bg = p.bg },
  NormalFloat = { fg = p.fg, bg = p.bgDim },
  FloatBorder = { fg = p.border, bg = p.bgDim },
  FloatTitle = { fg = p.fgBright, bg = p.bgDim, bold = true },
  Cursor = { fg = p.bg, bg = p.fgBright },
  lCursor = { fg = p.bg, bg = p.fgBright },
  CursorIM = { fg = p.bg, bg = p.fgBright },
  TermCursor = { fg = p.bg, bg = p.warn },
  CursorLine = { bg = p.bgDim },
  CursorColumn = { bg = p.bgDim },
  CursorLineNr = { fg = p.fgBright, bold = true },
  ColorColumn = { bg = p.bgDim },
  LineNr = { fg = p.muted },
  LineNrAbove = { fg = p.muted },
  LineNrBelow = { fg = p.muted },
  SignColumn = { fg = p.muted, bg = p.bg },
  FoldColumn = { fg = p.muted, bg = p.bg },
  Folded = { fg = p.fgMuted, bg = p.bgDim },
  Visual = { fg = p.fgBright, bg = p.border },
  VisualNOS = { bg = p.border },
  Search = { fg = p.bg, bg = p.warn },
  CurSearch = { fg = p.bg, bg = p.warn, bold = true },
  IncSearch = { fg = p.bg, bg = p.fgBright },
  Substitute = { fg = p.bg, bg = p.crit },
  MatchParen = { fg = p.fgBright, bg = p.bgSelection, bold = true },
  NonText = { fg = p.border },
  EndOfBuffer = { fg = p.bg },
  Whitespace = { fg = p.borderSubtle },
  SpecialKey = { fg = p.border },
  Conceal = { fg = p.muted },

  -- Popups / bars --------------------------------------------------------
  Pmenu = { fg = p.fg, bg = p.bgDim },
  PmenuSel = { fg = p.fgBright, bg = p.bgSelection, bold = true },
  PmenuKind = { fg = p.fgMuted, bg = p.bgDim },
  PmenuKindSel = { fg = p.fgBright, bg = p.bgSelection },
  PmenuExtra = { fg = p.muted, bg = p.bgDim },
  PmenuExtraSel = { fg = p.fgMuted, bg = p.bgSelection },
  PmenuSbar = { bg = p.border },
  PmenuThumb = { bg = p.muted },
  WildMenu = { fg = p.bg, bg = p.warn },
  StatusLine = { fg = p.fg, bg = "NONE" },
  StatusLineNC = { fg = p.muted, bg = "NONE" },
  StatusLineWin = { fg = accent.blue, bg = "NONE", bold = true },
  StatusLineFile = { fg = p.fg, bg = "NONE" },
  TabLine = { fg = p.fgMuted, bg = p.bg },
  TabLineSel = { fg = p.fgBright, bg = p.bgSelection, bold = true },
  TabLineFill = { bg = p.bg },
  WinBar = { fg = p.fg, bg = "NONE", bold = true },
  WinBarNC = { fg = p.fgMuted, bg = "NONE" },
  WinSeparator = { fg = p.borderSubtle, bg = p.bg },
  VertSplit = { fg = p.borderSubtle, bg = p.bg },
  MsgArea = { fg = p.fg, bg = "NONE" },
  MsgSeparator = { fg = p.border },
  Cmdline = { fg = p.fg, bg = "NONE" },
  QuickFixLine = { bg = p.bgSelection },

  -- Messages / filetypes -------------------------------------------------
  Directory = { fg = accent.blue },
  Title = { fg = p.fgBright, bold = true },
  ErrorMsg = { fg = p.crit, bold = true },
  WarningMsg = { fg = p.warn },
  ModeMsg = { fg = p.fgMuted },
  MoreMsg = { fg = accent.green },
  Question = { fg = accent.blue },
  Added = { fg = accent.green },
  Changed = { fg = accent.yellow },
  Removed = { fg = p.crit },

  -- Diff -----------------------------------------------------------------
  DiffAdd = { bg = "#0b1f12" },
  DiffChange = { bg = "#1f1a0b" },
  DiffDelete = { bg = "#2a1010" },
  DiffText = { bg = "#332b12", bold = true },

  -- Diagnostics ----------------------------------------------------------
  DiagnosticError = { fg = p.crit },
  DiagnosticWarn = { fg = p.warn },
  DiagnosticInfo = { fg = accent.cyan },
  DiagnosticHint = { fg = p.fgMuted },
  DiagnosticOk = { fg = accent.green },
  DiagnosticVirtualTextError = { fg = p.crit, bg = p.bgDim },
  DiagnosticVirtualTextWarn = { fg = p.warn, bg = p.bgDim },
  DiagnosticVirtualTextInfo = { fg = accent.cyan, bg = p.bgDim },
  DiagnosticVirtualTextHint = { fg = p.fgMuted, bg = p.bgDim },
  DiagnosticVirtualTextOk = { fg = accent.green, bg = p.bgDim },
  DiagnosticUnderlineError = { sp = p.crit, undercurl = true },
  DiagnosticUnderlineWarn = { sp = p.warn, undercurl = true },
  DiagnosticUnderlineInfo = { sp = accent.cyan, undercurl = true },
  DiagnosticUnderlineHint = { sp = p.fgMuted, undercurl = true },
  DiagnosticUnderlineOk = { sp = accent.green, undercurl = true },
  DiagnosticFloatingError = { fg = p.crit, bg = p.bgDim },
  DiagnosticFloatingWarn = { fg = p.warn, bg = p.bgDim },
  DiagnosticFloatingInfo = { fg = accent.cyan, bg = p.bgDim },
  DiagnosticFloatingHint = { fg = p.fgMuted, bg = p.bgDim },
  DiagnosticFloatingOk = { fg = accent.green, bg = p.bgDim },

  -- Git signs ------------------------------------------------------------
  GitSignsAdd = { fg = accent.green },
  GitSignsChange = { fg = accent.yellow },
  GitSignsDelete = { fg = p.crit },
  GitSignsTopdelete = { fg = p.crit },
  GitSignsChangedelete = { fg = accent.yellow },
  GitSignsUntracked = { fg = p.muted },

  -- Vim syntax -----------------------------------------------------------
  Comment = { fg = p.muted, italic = true },
  Constant = { fg = accent.orange },
  String = { fg = accent.green },
  Character = { fg = accent.green },
  Number = { fg = accent.orange },
  Boolean = { fg = accent.orange },
  Float = { fg = accent.orange },
  Identifier = { fg = p.fg },
  Function = { fg = accent.blue },
  Statement = { fg = accent.purple },
  Conditional = { fg = accent.purple },
  Repeat = { fg = accent.purple },
  Label = { fg = accent.purple },
  Operator = { fg = accent.cyan },
  Keyword = { fg = accent.purple },
  Exception = { fg = p.crit },
  PreProc = { fg = accent.cyan },
  Include = { fg = accent.purple },
  Define = { fg = accent.purple },
  Macro = { fg = accent.cyan },
  PreCondit = { fg = accent.cyan },
  Type = { fg = accent.cyan },
  StorageClass = { fg = accent.purple },
  Structure = { fg = accent.cyan },
  Typedef = { fg = accent.cyan },
  Special = { fg = accent.orange },
  SpecialChar = { fg = accent.orange },
  Tag = { fg = accent.blue },
  Delimiter = { fg = p.fgMuted },
  SpecialComment = { fg = p.muted },
  Debug = { fg = p.crit },
  Underlined = { underline = true },
  Ignore = { fg = p.muted },
  Error = { fg = p.crit, bold = true },
  Todo = { fg = p.bg, bg = p.warn, bold = true },
  SpellBad = { sp = p.crit, undercurl = true },
  SpellCap = { sp = accent.blue, undercurl = true },
  SpellLocal = { sp = accent.cyan, undercurl = true },
  SpellRare = { sp = accent.purple, undercurl = true },
}

for name, spec in pairs(groups) do
  vim.api.nvim_set_hl(0, name, spec)
end

-- Treesitter captures: link to the syntax groups above (nvim's hierarchical
-- fallback covers e.g. @variable.member -> @variable -> Identifier).
local links = {
  ["@comment"] = "Comment",
  ["@comment.documentation"] = "Comment",
  ["@constant"] = "Constant",
  ["@constant.builtin"] = "Constant",
  ["@constant.macro"] = "PreProc",
  ["@string"] = "String",
  ["@string.escape"] = "SpecialChar",
  ["@string.special"] = "Special",
  ["@string.special.url"] = "Underlined",
  ["@number"] = "Number",
  ["@number.float"] = "Float",
  ["@boolean"] = "Boolean",
  ["@identifier"] = "Identifier",
  ["@variable"] = "Identifier",
  ["@variable.builtin"] = "Special",
  ["@variable.parameter"] = "Identifier",
  ["@variable.member"] = "Identifier",
  ["@function"] = "Function",
  ["@function.builtin"] = "Function",
  ["@function.call"] = "Function",
  ["@function.macro"] = "PreProc",
  ["@constructor"] = "Function",
  ["@keyword"] = "Keyword",
  ["@keyword.function"] = "Keyword",
  ["@keyword.operator"] = "Operator",
  ["@keyword.return"] = "Keyword",
  ["@conditional"] = "Conditional",
  ["@repeat"] = "Repeat",
  ["@exception"] = "Exception",
  ["@include"] = "Include",
  ["@operator"] = "Operator",
  ["@type"] = "Type",
  ["@type.builtin"] = "Type",
  ["@type.definition"] = "Type",
  ["@namespace"] = "Identifier",
  ["@module"] = "Identifier",
  ["@attribute"] = "Special",
  ["@label"] = "Label",
  ["@tag"] = "Tag",
  ["@tag.attribute"] = "Special",
  ["@tag.delimiter"] = "Delimiter",
  ["@punctuation"] = "Delimiter",
  ["@punctuation.bracket"] = "Delimiter",
  ["@punctuation.delimiter"] = "Delimiter",
  ["@punctuation.special"] = "Special",
  ["@diff.plus"] = "DiffAdd",
  ["@diff.minus"] = "DiffDelete",
  ["@diff.delta"] = "DiffChange",
  ["@markup.heading"] = "Title",
  ["@markup.strong"] = { bold = true },
  ["@markup.italic"] = { italic = true },
  ["@markup.strikethrough"] = { strikethrough = true },
  ["@markup.link"] = "Underlined",
  ["@markup.link.url"] = "Underlined",
  ["@markup.raw"] = "String",
  ["@markup.list"] = "Special",
  ["@markup.quote"] = "Comment",
}

for from, to in pairs(links) do
  if type(to) == "string" then
    vim.api.nvim_set_hl(0, from, { link = to })
  else
    vim.api.nvim_set_hl(0, from, to)
  end
end

vim.g.colors_name = "mux-black"
-- Let plugins that hook ColorScheme (blink.cmp, snacks, ...) register their
-- highlight groups/links against the palette above.
vim.api.nvim_exec_autocmds("ColorScheme", {})
