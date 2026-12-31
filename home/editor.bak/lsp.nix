# Native Neovim 0.11+ LSP setup, which-key groups, :Center pads, and treechat loader.
{ pkgs, ... }:
let
  vueLsPath = "${pkgs.vue-language-server}/lib/language-tools/packages/language-server";
in
{
  programs.nixvim.extraConfigLua = ''
    -- ================= LSP =================
    local capabilities = require("blink.cmp").get_lsp_capabilities()

    vim.lsp.config("lua_ls", {
      capabilities = capabilities,
      settings = { Lua = { diagnostics = { globals = { "vim" } } } },
    })
    vim.lsp.config("vue_ls", { capabilities = capabilities })
    vim.lsp.config("clangd", { capabilities = capabilities })
    vim.lsp.config("nixd", { capabilities = capabilities })
    vim.lsp.config("ts_ls", {
      capabilities = capabilities,
      init_options = {
        plugins = {
          {
            name = "@vue/typescript-plugin",
            location = "${vueLsPath}",
            languages = { "vue" },
          },
        },
      },
      filetypes = { "javascript", "javascriptreact", "typescript", "typescriptreact", "vue" },
    })

    for _, srv in ipairs({ "lua_ls", "vue_ls", "ts_ls", "clangd", "nixd" }) do
      vim.lsp.enable(srv)
    end

    vim.api.nvim_create_autocmd("LspAttach", {
      callback = function(args)
        local opts = { buffer = args.buf, silent = true }
        vim.keymap.set("n", "gd", vim.lsp.buf.definition, vim.tbl_extend("force", opts, { desc = "Go to Definition" }))
        vim.keymap.set("n", "K", vim.lsp.buf.hover, vim.tbl_extend("force", opts, { desc = "Hover Docs" }))
        vim.keymap.set("n", "<leader>rn", vim.lsp.buf.rename, vim.tbl_extend("force", opts, { desc = "Rename Variable" }))
        vim.keymap.set("n", "<leader>ca", vim.lsp.buf.code_action, vim.tbl_extend("force", opts, { desc = "Code Action" }))
      end,
    })

    -- ============ which-key groups ============
    require("which-key").add({
      { "<leader>f", group = "Find" },
      { "<leader>c", group = "Code" },
      { "<leader>r", group = "Rename/Refactor" },
      { "<leader>t", group = "Terminal" },
      { "<leader>g", group = "Git" },
    })

    -- ============ :Center ============
    local ratio = 1 / 2
    local pads = {}
    local centered = false -- stays true while there is no room for pads

    local function close_pads()
      for _, w in ipairs(pads) do
        if vim.api.nvim_win_is_valid(w) then vim.api.nvim_win_close(w, true) end
      end
      pads = {}
    end

    local function open_pads()
      close_pads()
      -- An open treechat keeps its own column at the right edge; center the
      -- code in what is left, at 80+ columns where that fits.
      local columns, chat, chat_width = vim.o.columns, nil, nil
      for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
        if vim.bo[vim.api.nvim_win_get_buf(w)].filetype == "treechat" then
          chat, chat_width = w, vim.api.nvim_win_get_width(w)
          columns = columns - chat_width - 1
        end
      end
      local content = math.floor(columns * ratio)
      if chat then content = math.max(content, math.min(columns, 80)) end
      if content < 60 then return end
      local side = math.floor((columns - content) / 2) - 1
      if side < 1 then return end

      local main = vim.api.nvim_get_current_win()
      for _, cmd in ipairs({ "topleft vsplit", "botright vsplit" }) do
        vim.cmd(cmd)
        local win = vim.api.nvim_get_current_win()
        local buf = vim.api.nvim_create_buf(false, true)
        vim.bo[buf].buftype = "nofile"
        vim.bo[buf].bufhidden = "wipe"
        vim.bo[buf].swapfile = false
        vim.api.nvim_win_set_buf(win, buf)
        vim.api.nvim_win_set_width(win, side)
        vim.wo[win].number = false
        vim.wo[win].relativenumber = false
        vim.wo[win].signcolumn = "no"
        vim.wo[win].cursorline = false
        vim.wo[win].winfixwidth = true
        vim.wo[win].fillchars = "eob: "
        vim.wo[win].statusline = " "
        vim.wo[win].winhighlight = "StatusLine:Normal,StatusLineNC:Normal,WinSeparator:Normal"
        pads[#pads + 1] = win
      end
      -- Put the chat back at the edge first; moving it resizes the pads, and
      -- resizing the right pad resizes the chat.
      if chat then require("treechat.chat").dock() end
      for _, w in ipairs(pads) do vim.api.nvim_win_set_width(w, side) end
      if chat then
        vim.api.nvim_win_set_width(chat, chat_width)
        vim.api.nvim_win_set_width(pads[1], side)
      end
      vim.api.nvim_set_current_win(main)
    end

    vim.api.nvim_create_user_command("Center", function()
      centered = not centered
      if centered then open_pads() else close_pads() end
    end, {})
    vim.api.nvim_create_user_command("CenterRatio", function(o)
      ratio = tonumber(o.args) or ratio
      if centered then open_pads() end
    end, { nargs = 1 })
    vim.api.nvim_create_autocmd("VimResized", {
      callback = vim.schedule_wrap(function() if centered then open_pads() end end),
    })
    -- Re-center when the chat opens or closes.
    vim.api.nvim_create_autocmd({ "BufWinEnter", "BufWinLeave" }, {
      pattern = "treechat://chat",
      callback = vim.schedule_wrap(function() if centered then open_pads() end end),
    })
    vim.keymap.set("n", "<leader>z", "<cmd>Center<cr>", { desc = "Center buffer" })
    vim.api.nvim_create_autocmd("QuitPre", {
      callback = function()
        local is_pad = {}
        for _, w in ipairs(pads) do is_pad[w] = true end
        local real = 0
        for _, w in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
          if not is_pad[w] and vim.api.nvim_win_get_config(w).relative == "" then
            real = real + 1
          end
        end
        if real <= 1 then close_pads() end
      end,
    })

    -- ============ treechat (local dev checkout) ============
    local treechat_dir = vim.fn.expand("~/p/treechat.nvim")
    if vim.fn.isdirectory(treechat_dir) == 1 then
      vim.opt.rtp:prepend(treechat_dir)
      local ok, err = pcall(function() require("treechat").setup({}) end)
      if not ok then vim.notify("treechat: " .. err, vim.log.levels.WARN) end
    end
  '';
}
