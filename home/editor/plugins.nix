# Declarative Nixvim plugins (completion, notes, telescope, git, formatting, etc.).
{ ... }:
let
  prettier = [ "prettierd" ];
in
{
  programs.nixvim.plugins = {
    # --- Completion ---
    friendly-snippets.enable = true;
    blink-cmp = {
      enable = true;
      settings = {
        keymap.preset = "default";
        appearance = {
          use_nvim_cmp_as_default = true;
          nerd_font_variant = "mono";
        };
        sources.default = [ "lsp" "path" "snippets" "buffer" ];
      };
    };

    # --- Notes & inline media ---
    obsidian = {
      enable = true;
      settings = {
        legacy_commands = false;
        workspaces = [{ name = "notes"; path = "~/obsidian-vaults/notes"; }];
        new_notes_location = "current_dir";
        note_id_func.__raw = ''require("obsidian.builtin").title_id'';
        frontmatter.enabled = false;
      };
    };

    snacks = {
      enable = true;
      settings.image.enabled = true;
    };

    # --- Auto-pairing & syntax ---
    nvim-autopairs = {
      enable = true;
      settings.check_ts = true;
    };
    ts-autotag.enable = true;
    treesitter = {
      enable = true;
      settings.highlight.enable = true;
    };

    # --- Fuzzy finder ---
    telescope = {
      enable = true;
      extensions.ui-select.enable = true;
      extensions.fzf-native = {
        enable = true;
        settings = {
          fuzzy = true;
          override_generic_sorter = true;
          override_file_sorter = true;
          case_mode = "smart_case";
        };
      };
      keymaps = {
        "<leader>ff" = { action = "find_files"; options.desc = "Telescope find files"; };
        "<leader>fg" = { action = "live_grep"; options.desc = "Telescope live grep"; };
        "<leader>fb" = { action = "buffers"; options.desc = "Telescope buffers"; };
        "<leader>fh" = { action = "help_tags"; options.desc = "Telescope help tags"; };
        "<leader>/" = { action = "current_buffer_fuzzy_find"; options.desc = "Search current buffer"; };
      };
    };

    # --- Terminal & explorer ---
    toggleterm = {
      enable = true;
      settings = { direction = "horizontal"; size = 15; };
    };
    oil = {
      enable = true;
      settings = {
        default_file_explorer = true;
        view_options.show_hidden = true;
        keymaps."q" = "actions.close";
      };
    };

    # --- Git ---
    gitsigns = {
      enable = true;
      settings.on_attach.__raw = ''
        function(bufnr)
          local gs = require('gitsigns')
          local function map(mode, lhs, rhs, desc)
            vim.keymap.set(mode, lhs, rhs, { buffer = bufnr, desc = desc })
          end
          map('n', ']c', function()
            if vim.wo.diff then vim.cmd.normal({ ']c', bang = true }) else gs.nav_hunk('next') end
          end, 'Next hunk')
          map('n', '[c', function()
            if vim.wo.diff then vim.cmd.normal({ '[c', bang = true }) else gs.nav_hunk('prev') end
          end, 'Prev hunk')
          map('n', '<leader>gs', gs.stage_hunk, 'Stage hunk (toggle)')
          map('n', '<leader>gr', gs.reset_hunk, 'Reset hunk')
          map('v', '<leader>gs', function() gs.stage_hunk({ vim.fn.line('.'), vim.fn.line('v') }) end, 'Stage selection')
          map('v', '<leader>gr', function() gs.reset_hunk({ vim.fn.line('.'), vim.fn.line('v') }) end, 'Reset selection')
          map('n', '<leader>gS', gs.stage_buffer, 'Stage buffer')
          map('n', '<leader>gR', gs.reset_buffer, 'Reset buffer')
          map('n', '<leader>gp', gs.preview_hunk, 'Preview hunk')
          map('n', '<leader>gb', function() gs.blame_line({ full = true }) end, 'Blame line')
          map('n', '<leader>gd', gs.diffthis, 'Diff this')
          map('n', '<leader>gt', gs.toggle_current_line_blame, 'Toggle line blame')
          map({ 'o', 'x' }, 'ih', gs.select_hunk, 'Select hunk')
        end
      '';
    };

    # --- Transcript rendering, hints, CSV ---
    render-markdown = {
      enable = true;
      settings = {
        file_types = [ "treechat" ];
        code = { highlight = "TreechatCode"; highlight_inline = "TreechatCodeInline"; };
      };
    };
    which-key.enable = true;
    csvview = {
      enable = true;
      settings = {
        view.display_mode = "border";
        keymaps = {
          textobject_field_inner = { __unkeyed-1 = "if"; mode = [ "o" "x" ]; };
          textobject_field_outer = { __unkeyed-1 = "af"; mode = [ "o" "x" ]; };
          jump_next_field_end = { __unkeyed-1 = "<Tab>"; mode = [ "n" "v" ]; };
          jump_prev_field_end = { __unkeyed-1 = "<S-Tab>"; mode = [ "n" "v" ]; };
        };
      };
    };

    # --- Formatting ---
    conform-nvim = {
      enable = true;
      settings = {
        formatters_by_ft = {
          lua = [ "stylua" ];
          nix = [ "nixfmt" ];
          c = [ "clang-format" ];
          cpp = [ "clang-format" ];
          javascript = prettier;
          typescript = prettier;
          javascriptreact = prettier;
          typescriptreact = prettier;
          vue = prettier;
          css = prettier;
          html = prettier;
          json = prettier;
          jsonc = prettier;
          markdown = prettier;
          yaml = prettier;
        };
        # Skip markdown (prettier rewrites `- [ ]`) and hand-formatted nix; use <leader>cf manually.
        format_on_save.__raw = ''
          function(bufnr)
            local ft = vim.bo[bufnr].filetype
            if ft == "markdown" or ft == "nix" then return end
            return { timeout_ms = 1500, lsp_format = "fallback" }
          end
        '';
      };
    };
  };
}
