# Declarative user programs: git, gh, lazygit, opencode, hex, direnv, atuin,
# herdr config, and the claude systemd resource slice.
{ pkgs, lib, inputs, config, ... }: {
  imports = [ inputs.hex.homeManagerModules.default ];

  xdg.configFile."herdr/config.toml".source = ./herdr.toml;

  # Read-only symlink: add connections here, not in the lazysql UI.
  xdg.configFile."lazysql/config.toml".source = ./lazysql.toml;
  # herdr-core (Herdr app's runtime): after a reboot, lost terminals come back
  # as shells; show the lost program's last screen above the new shell.
  xdg.configFile."herdr-core/config.toml".text = ''
    restore_screen = true
  '';

  xdg.desktopEntries.ghostty = {
    name = "Ghostty";
    exec = "ghostty";
    terminal = false;
    categories = [ "System" "TerminalEmulator" ];
  };

  programs.git = {
    enable = true;
    settings = {
      user = {
        name = "TusharW4ni";
        email = "reachtusharwani@gmail.com";
        signingkey = "${config.home.homeDirectory}/.ssh/id_ed25519.pub";
      };
      gpg = {
        format = "ssh";
        ssh.allowedSignersFile = "${config.home.homeDirectory}/.ssh/allowed_signers";
      };
      commit.gpgsign = true;
      tag.gpgsign = true;
    };
  };

  programs.gh = {
    enable = true;
    settings.git_protocol = "https";
    gitCredentialHelper.enable = true;
    extensions = [ pkgs.gh-dash ];
  };

  programs.lazygit.enable = true;

  # OpenCode TUI coding agent (`~/.config/opencode/{opencode,tui}.json`).
  # Log in with `opencode auth login`.
  programs.opencode = {
    enable = true;
    settings = {
      autoupdate = false;
      # Amazon Ergo-1.0 on Bedrock (API key in ~/.local/share/opencode/auth.json; expires 2027-03-02).
      provider.bedrock-runtime = {
        npm = "@ai-sdk/openai-compatible";
        name = "Amazon Bedrock";
        options.baseURL = "https://bedrock-runtime.us-east-2.amazonaws.com/openai/v1";
        models."global.amazon.ergo-1.0" = {
          name = "Ergo 1.0";
          limit = { context = 1048568; output = 32768; };
          variants = lib.genAttrs [ "low" "medium" "high" "xhigh" "max" ] (e: {
            reasoningEffort = e;
          });
        };
      };
      # model = "bedrock-runtime/global.amazon.ergo-1.0";
      model = "openrouter/deepseek/deepseek-v4.1-flash-1214";
      provider.openrouter = {
        models."openrouter/deepseek/deepseek-v4.1-flash-1214".options.provider = {
          sort = "throughput";
          allow_fallbacks = true;
        };
      };
    };
    tui.theme = "system";
  };

  # Hex local voice dictation (systemd user service bound to graphical-session.target).
  programs.hex = {
    enable = true;
    autostart = true;
    installModel = true;
    # Hyprland ignores this via GlobalShortcuts; real bind is in home/hypr/main.lua.
    shortcut = "ctrl+shift+space";
  };

  # Auto-enter project dev shells on cd (.envrc -> `use flake`).
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
    config.global.hide_env_diff = true;
  };

  # SQLite shell history with fuzzy TUI on Ctrl-R / Up.
  programs.atuin = {
    enable = true;
    settings.update_check = false;
    # atuin 18.21 binds "?" to Atuin AI, which collides with `_llm_enter` in home/shell/zsh.nix.
    flags = [ "--disable-ai" ];
  };

  # Keep Claude Code sessions (wrapped by `claude` in home/scripts.nix) from
  # starving desktop apps; OOM kills only the single worst session.
  systemd.user.slices.claude = {
    Unit.Description = "Claude Code sessions";
    Slice = {
      CPUWeight = 20;
      ManagedOOMMemoryPressure = "kill";
      ManagedOOMMemoryPressureLimit = "60%";
    };
  };
}
