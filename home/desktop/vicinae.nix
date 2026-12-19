# Super+Space launcher: apps, calculator, file search (f), clipboard
# history (v), and "ask Claude" (c <prompt>) in Chrome.
{ pkgs, lib, config, theme, ... }:
let
  c = theme.colors;
  home = config.home.homeDirectory;
  # Launch every app/script in its own systemd scope so it survives vicinae restarts.
  scope = "${pkgs.systemd}/bin/systemd-run --user --scope --collect --quiet --slice=app.slice --";
  setsid = "${pkgs.util-linux}/bin/setsid";
  chrome = "${pkgs.google-chrome}/bin/google-chrome-stable";

  # Vicinae skips symlinked scripts (#1331), so copy them into one store directory.
  scripts = {
    ask-claude = ''
      #!${pkgs.bash}/bin/bash
      # @vicinae.schemaVersion 1
      # @vicinae.title Ask Claude
      # @vicinae.mode silent
      # @vicinae.keywords ["claude", "ai"]
      # @vicinae.argument1 { "type": "text", "placeholder": "prompt", "percentEncoded": true }
      ${setsid} -f ${scope} ${chrome} --profile-directory=Default "https://claude.ai/new?q=$1" >/dev/null 2>&1
      echo "Asked Claude"
    '';
  } // config.vicinaeScripts;

  scriptDir = pkgs.runCommandLocal "vicinae-scripts" { } (''
    mkdir -p $out
  '' + lib.concatStrings (lib.mapAttrsToList (n: text: ''
    install -m755 ${pkgs.writeText n text} $out/${n}
  '') scripts));
in
{
  # Other modules (e.g. home/desktop/hub.nix) contribute script commands here.
  options.vicinaeScripts = lib.mkOption {
    type = lib.types.attrsOf lib.types.lines;
    default = { };
    description = "Extra Vicinae script commands, name -> script text.";
  };

  config = {
    programs.vicinae = {
      enable = true;
      systemd.enable = true;
      enableFirefoxIntegration = false;

      themes.pure-black = {
        meta = {
          version = 1;
          name = "Pure Black";
          description = "#000 everything";
          variant = "dark";
          inherits = "vicinae-dark";
        };
        colors = {
          core = {
            background = c.bg;
            foreground = c.fg;
            secondary_background = c.bg;
            border = c.bgSelection;
            accent = c.fg;
            accent_foreground = c.bg;
          };
          main_window = { border = c.border; footer.background = c.bg; };
          settings_window.border = c.border;
          text = {
            muted = c.fgMuted;
            placeholder = c.muted;
            selection = { background = c.fg; foreground = c.bg; };
          };
          input = { border = c.bgSelection; border_focus = c.muted; };
          list.item.selection = {
            background = c.bgSelection;
            secondary_background = c.bgSelection;
            foreground = c.fgBright;
            secondary_foreground = c.fgBright;
          };
          grid.item.background = c.bgDim;
          scrollbars.background = c.border;
          loading = { bar = c.fg; spinner = c.fg; };
        };
      };

      settings = {
        theme = { light.name = "pure-black"; dark.name = "pure-black"; };
        font = {
          rendering = "native";
          normal.family = theme.fonts.ui;
        };
        launcher_window = {
          opacity = 1.0;
          material = "none";
          rounding = 6;
          client_side_decorations = { enabled = true; border_width = 1; shadow_size = 0; };
          layer_shell = { enabled = true; keyboard_interactivity = "exclusive"; layer = "top"; };
        };
        escape_key_behavior = "close_window";
        pop_to_root_on_close = true;
        tray.enabled = false;
        search_files_in_root = false; # file search lives behind the "f" alias
        telemetry.system_info = false;
        favorites = [ "clipboard:history" ];
        fallbacks = [ "scripts:ask-claude" "files:search" ];
        providers = {
          files.preferences = {
            autoIndexing = true;
            indexingPaths = [ home ];
            excludedIndexingPaths = [ "${home}/gdrive" ];
          };
          applications.preferences.launchPrefix = scope;
          files.entrypoints.search.alias = "f";
          clipboard.entrypoints.history.alias = "v";
          scripts.preferences.customDirs = [ "${scriptDir}" ];
          scripts.entrypoints."ask-claude".alias = "c";
        };
      };
    };

    # Keep rg/fd (and anything honoring ~/.ignore) out of the Drive mount.
    home.file.".ignore".text = "/gdrive/\n";
  };
}
