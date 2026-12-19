{ pkgs, lib, inputs, config, ... }:
let
  herdrCore = pkgs.callPackage ../pkgs/herdr-core.nix { };
  nixos-switch = pkgs.writeShellScriptBin "nixos-switch" ''
    set -eo pipefail
    CONFIG_DIR="$HOME/nixos-config"

    cd "$CONFIG_DIR"

    # `nixos-switch --update [input...]` bumps the named flake inputs (all of
    # them when none are named) before rebuilding. Any other flags are passed
    # through to nixos-rebuild untouched.
    # `herdr` (or no name) also bumps the herdr desktop app + core, which are
    # release tarballs in pkgs/herdr-{app,core}.nix, not flake inputs.
    bump_herdr() {
      local k f v h
      for k in core app; do
        f=pkgs/herdr-$k.nix
        read -r v h < <(${pkgs.curl}/bin/curl -fsSL "https://releases.herdr.dev/$k/latest.json" \
          | ${pkgs.jq}/bin/jq -r '[.version, .targets["linux-x86_64"].sha256] | @tsv')
        [[ $v =~ ^[0-9]+(\.[0-9]+)*$ && $h =~ ^[0-9a-f]{64}$ ]] || { echo "herdr-$k: bad manifest" >&2; return 1; }
        sed -i -E "s/^(  version = \")[^\"]*/\1$v/; s/^(    sha256 = \")[^\"]*/\1$h/" "$f"
        echo "herdr-$k: $v"
      done
    }
    if [ "$1" = "--update" ] || [ "$1" = "-u" ]; then
      shift
      inputs=()
      while [ $# -gt 0 ] && [ "''${1#-}" = "$1" ]; do inputs+=("$1"); shift; done
      if [ ''${#inputs[@]} -eq 0 ] || [[ " ''${inputs[*]} " == *" herdr "* ]]; then bump_herdr; fi
      nix flake update "''${inputs[@]}"
    fi

    # Commit BEFORE the sudo rebuild so Nix hashes a CLEAN tree. Rebuilding
    # against a dirty tree makes Nix (running as root) write root-owned
    # objects into .git/objects, which then break later user-level git/nix
    # operations. Commit provisionally, then amend with the generation number.
    if [ -n "$(git status --porcelain)" ]; then
      git add -A
      git --no-pager diff --cached
      git commit -q -m "switch: pending ($(date '+%Y-%m-%d %H:%M'))"
      COMMITTED=1
    fi

    # Prompt for the password now: once nom owns the screen it paints over
    # sudo's prompt and the switch looks hung.
    sudo -v

    # nom (nix-output-monitor) draws the build as a live dependency tree.
    sudo nixos-rebuild switch --flake "$CONFIG_DIR#nixos-vivobook" \
      --log-format internal-json -v "$@" |& ${pkgs.nix-output-monitor}/bin/nom --json

    if [ -n "$COMMITTED" ]; then
      GENERATION=$(sudo nix-env --list-generations --profile /nix/var/nix/profiles/system | tail -1 | awk '{print $1}')
      git commit -q --amend -m "switch: generation $GENERATION ($(date '+%Y-%m-%d %H:%M'))"
      git push origin main
    else
      echo "nixos-switch: nothing new to commit"
    fi
  '';
  # `devices [url]` opens the app as an iPhone and an iPad (WebKit, the engine
  # Safari uses) plus a desktop Chrome window, all against one dev server.
  # Each device keeps its own login in ~/.local/state/devices.
  devices = pkgs.writeShellScriptBin "devices" ''
    URL="''${1:-http://localhost:3000}"
    STATE="$HOME/.local/state/devices"
    mkdir -p "$STATE"
    open_device() {
      local name="$1" file="$STATE/$2.json"
      [ -s "$file" ] || echo '{"cookies":[],"origins":[]}' > "$file"
      ${pkgs.playwright-test}/bin/playwright open -b webkit --device="$name" \
        --load-storage="$file" --save-storage="$file" "$URL" &
    }
    open_device "iPhone 15 Pro" iphone
    open_device "iPad Pro 11" ipad
    google-chrome-stable --new-window "$URL" >/dev/null 2>&1 &
    wait
  '';
  # `scan [path/name]` scans one page from the Epson WF-2530 (see
  # modules/system/printing.nix) to a PNG. A bare name lands in the current
  # directory; .png is appended if missing; no argument = timestamped name.
  scan = pkgs.writeShellScriptBin "scan" ''
    set -e
    out="''${1:-scan-$(date +%Y%m%d-%H%M%S)}"
    case "$out" in *.png) ;; *) out="$out.png" ;; esac
    mkdir -p "$(dirname "$out")"
    scanimage -d epson2:net:192.168.1.73 --mode Color --resolution 300 \
      --format=png -o "$out"
    echo "$out"
  '';
  # Every Claude Code session gets its own systemd scope in claude.slice
  # (below). The slice's low CPU weight keeps the desktop responsive when
  # sessions max out the CPU, and under memory pressure systemd-oomd kills
  # the single worst session instead of the whole Ghostty window. Shadows the
  # system claude-code package, which comes later on PATH.
  claude = pkgs.writeShellScriptBin "claude" ''
    real=/run/current-system/sw/bin/claude
    # No user systemd bus (e.g. a bare TTY): run it directly.
    [ -S "''${XDG_RUNTIME_DIR:-/nonexistent}/bus" ] || exec "$real" "$@"
    exec ${pkgs.systemd}/bin/systemd-run --user --scope --quiet --collect --slice=claude.slice -- "$real" "$@"
  '';
in
{
  imports = [
    ./omp.nix
    inputs.hex.homeManagerModules.default
    inputs.nixvim.homeModules.nixvim
    ./nvim.nix
  ];

  home.username = "tushar";
  home.homeDirectory = "/home/tushar";
  home.stateVersion = "26.05";

  # `bun add -g` drops binaries (e.g. hntui) into ~/.bun/bin. The tools
  # themselves are imperative/mutable, but keeping this on PATH declaratively
  # means they're runnable by name once installed.
  # ~/.local/bin: upstream `curl | bash` installers (e.g. terminal-browser)
  # drop wrapper scripts here. Like ~/.bun/bin, the binaries are imperative;
  # keeping the dir on PATH declaratively makes them runnable by name.
  home.sessionPath = [ "$HOME/.bun/bin" "$HOME/.local/bin" ];

  home.packages = with pkgs; [
    claude # scope wrapper (above)
    nixos-switch
    nix-output-monitor # `nom build`, `nom develop`, `nom shell` for ad-hoc builds
    devices
    scan
    img2pdf # lossless PNG/JPEG -> PDF: img2pdf *.png -o out.pdf
    # Playwright CLI wired to nixpkgs' own browsers (incl. WebKit); the
    # browsers Playwright downloads itself don't run on NixOS.
    playwright-test
    # Neovim itself is provided by nixvim (see ./nvim.nix). ripgrep/fd stay
    # here for interactive shell use (nixvim also puts them on nvim's PATH).
    jq
    ripgrep
    fd
    fzf # also used by the Tab completion widget in programs.bash.initExtra
    cmatrix
    unzip
    timg
    ffmpeg
    # C/C++ toolchain: clang (also provides cc/c++) plus clangd,
    # clang-format and clang-tidy from clang-tools.
    clang
    clang-tools
    # Wayland clipboard provider. Required for nvim's clipboard=unnamedplus
    # (the `+` register) — without it c/cw/y/d error on every op.
    wl-clipboard
    # python3: required by Claude Code plugin hooks (e.g. yap-with-claude)
    # that shell out to `python3`; macOS ships it, NixOS does not.
    python3
    discord
    slack
    obsidian
    (anki.withAddons [ ankiAddons.anki-connect ])
    freecad
    blender
    # Google Antigravity (agentic VS Code fork). Unfree; nixpkgs-packaged, so
    # in-app self-update is off: `ns -u nixpkgs` to bump.
    antigravity-ide
    # AWS CLI v2. `aws configure`/`aws sso login` write creds to ~/.aws, which
    # is outside the Nix store and persists across rebuilds.
    awscli2
    # Bitwarden CLI (`bw`); also the backend the Bitwarden MCP server shells out to.
    bitwarden-cli
    # Bun runtime. Lets `bunx`/`bun add -g` run npm-published TUIs & tools
    # through a nix-patched runtime, avoiding the `curl | sh` prebuilt-binary
    # dynamic-linker breakage on NixOS.
    bun
    # Node.js 24 "Krypton" (current LTS), nix-patched so its binary runs
    # natively on NixOS. Provides `node`/`npm`/`npx` on PATH — needed by node
    # CLI tools and by the caveman plugin's hooks (which call a bare `node`).
    nodejs_24
    inputs.herdr.packages.${pkgs.stdenv.hostPlatform.system}.default
    inputs.collie.packages.${pkgs.stdenv.hostPlatform.system}.collie
    # Herdr desktop app + herdr-core runtime (separate from the TUI above).
    # Prebuilt release binaries, see pkgs/herdr-{core,app}.nix to bump.
    (pkgs.callPackage ../pkgs/herdr-app.nix { herdr-core = herdrCore; })
    herdrCore
    # Source-built from pkgs/claude-sync.nix (bump version there to update;
    # `claude-sync update` can't self-update the read-only Nix store).
    (pkgs.callPackage ../pkgs/claude-sync.nix { })
    # Slack TUI, source-built from pkgs/slk.nix.
    (pkgs.callPackage ../pkgs/slk.nix { })
    # pi coding agent. Also the harness behind treechat.nvim (pi --mode rpc).
    # API keys live in ~/.pi/agent (run `pi`, then /login), outside the store.
    pi-coding-agent
    z-library-desktop
  ];

  xdg.configFile."herdr/config.toml".source = ./herdr.toml;

  programs.home-manager.enable = true;

  xdg.desktopEntries.ghostty = {
    name = "Ghostty";
    exec = "ghostty";
    terminal = false;
    categories = [ "System" "TerminalEmulator" ];
  };

  programs.git = {
    enable = true;
    settings.user.name = "TusharW4ni";
    settings.user.email = "reachtusharwani@gmail.com";
    settings.user.signingkey = "${config.home.homeDirectory}/.ssh/id_ed25519.pub";
    settings.gpg.format = "ssh";
    settings.gpg.ssh.allowedSignersFile =
      "${config.home.homeDirectory}/.ssh/allowed_signers";
    settings.commit.gpgsign = true;
    settings.tag.gpgsign = true;
  };

  programs.gh = {
    enable = true;
    settings.git_protocol = "https";
    gitCredentialHelper.enable = true;
    extensions = [ pkgs.gh-dash ];
  };

  programs.lazygit.enable = true;

  # OpenCode TUI coding agent. Writes ~/.config/opencode/{opencode,tui}.json.
  # "system" theme uses the terminal's own (pure black) background; nix owns
  # the binary, so no self-update. Log in with `opencode auth login`.
  programs.opencode = {
    enable = true;
    package = pkgs.callPackage ../pkgs/opencode.nix { };
    settings = {
      autoupdate = false;
      # Amazon Ergo-1.0 on Bedrock (parone-personal account). The API key lives in
      # ~/.local/share/opencode/auth.json under "bedrock-runtime"; it expires 2027-03-02.
      provider.bedrock-runtime = {
        npm = "@ai-sdk/openai-compatible";
        name = "Amazon Bedrock";
        options.baseURL = "https://bedrock-runtime.us-east-2.amazonaws.com/openai/v1";
        # Each request reserves its full output limit against the account quota.
        models."global.amazon.ergo-1.0" = {
          name = "Ergo 1.0";
          limit = {
            context = 1048568;
            output = 32768;
          };
          # Cycle in the TUI with the variant_cycle keybind (ctrl+t).
          variants = lib.genAttrs [ "low" "medium" "high" "xhigh" "max" ] (e: {
            reasoningEffort = e;
          });
        };
      };
      model = "bedrock-runtime/global.amazon.ergo-1.0";
    };
    tui.theme = "system";
  };

  # Hex local voice dictation (github:anomalyco/hex). The module installs the
  # package and runs `hex service` as a systemd user service bound to
  # graphical-session.target (active under both Hyprland and Plasma here).
  # installModel downloads the selected transcription model from a one-shot
  # user service once the network is up; drop it to install the model by hand
  # with `hex model install`.
  programs.hex = {
    enable = true;
    autostart = true;
    installModel = true;
    # Hyprland ignores this key (its GlobalShortcuts portal grants the
    # shortcut without one; the real bind is in home/hypr/main.lua). Kept in
    # sync so Hex's Settings shows the key that actually dictates.
    shortcut = "ctrl+shift+space";
  };

  nix.gc = {
    automatic = true;
    dates = "weekly";
    options = "--delete-older-than 14d";
  };

  # Claude Code sessions (see the claude wrapper above). CPUWeight is
  # relative to the desktop apps' 100: under contention they get 5x the CPU.
  systemd.user.slices.claude = {
    Unit.Description = "Claude Code sessions";
    Slice = {
      CPUWeight = 20;
      ManagedOOMMemoryPressure = "kill";
      ManagedOOMMemoryPressureLimit = "60%";
    };
  };

  programs.bash.enable = true;
  # claude-code is a system package (hosts/nixos-vivobook/default.nix:41), so `claude`
  # is always on PATH — no `command -v` guard needed. These land via
  # shellAliases, which home-manager writes AFTER bash's interactive guard;
  # bashrcExtra ran at the very top of .bashrc, before PATH was ready, so the
  # guard could fail and the aliases silently vanish.
  #   c  -> claude (auto mode)
  #   cw -> claude in a fresh git worktree (auto mode; accepts an optional name)
  #   n  -> nvim . with no argument, nvim <args> otherwise
  #   ghe -> gh issue view
  #   o  -> omp (see ./omp.nix)
  #   ponder -> headless ponder-skill loop: ponder [repo] [sleep-seconds]
  programs.bash.shellAliases = {
    ns = "nixos-switch";
    c = "claude --permission-mode auto";
    cw = "claude --permission-mode auto --worktree";
    o = "omp";
    f = "fzf";
    oc = "opencode";
    ponder = "~/.claude/skills/ponder/scripts/ponder.sh";
    yazi = "y"; # the y wrapper cds into yazi's last directory on exit
    "..." = "cd ../..";
    "...." = "cd ../../..";
    ava = "cd ~/w/app.avagolf.com";
    ava-cw = "cd ~/w/app.avagolf.com && cw";
  };

  # claude-sync integration: keep sessions synced with the R2 remote.
  # The config.yaml + age-key.txt are delivered by agenix (see
  # modules/system/secrets.nix); this only decides WHEN to push/pull.
  programs.bash.initExtra = ''
    # Put bun's global-install bin dir (`bun add -g` → ~/.bun/bin) on PATH for
    # interactive shells. home.sessionPath only covers LOGIN shells via
    # hm-session-vars.sh — and that file self-guards with __HM_SESS_VARS_SOURCED,
    # which existing desktop sessions already carry, so re-sourcing is a no-op.
    # Set it directly here instead; the case guard keeps it idempotent.
    case ":$PATH:" in
      *":$HOME/.bun/bin:"*) ;;
      *) export PATH="$HOME/.bun/bin:$PATH" ;;
    esac

    # Same deal for ~/.local/bin, where `curl | bash` installers drop wrappers.
    case ":$PATH:" in
      *":$HOME/.local/bin:"*) ;;
      *) export PATH="$HOME/.local/bin:$PATH" ;;
    esac

    # TODO(human): decide the auto-sync trigger and fill this in.

    # n -> nvim . with no argument, nvim <args> otherwise (aliases can't
    # branch on $#, so this is a function). Definition doesn't need `nvim`
    # on PATH — it's resolved at call time.
    n() {
      if [ "$#" -eq 0 ]; then
        nvim .
      else
        nvim "$@"
      fi
    }

    # ghe -> view a GitHub issue in a readonly nvim buffer (gh issue view
    # prints markdown; `gh issue view 42 --comments` also works).
    # NB: the `-` (read stdin) must come BEFORE the -c commands, otherwise
    # nvim opens an empty buffer (verified with --headless, 2026-06).
    ghe() {
      gh issue view "$@" | nvim -R - -c 'set ft=markdown buftype=nofile'
    }

    # "? question" + Enter: chat with Claude Code (haiku, auto mode) instead
    # of running the line; the reply streams below it. Tool calls show as dim
    # "· Bash ..." lines. One conversation per shell (resumed by session id);
    # a bare "?" starts a new one, "?/model <name>" switches model. The line goes to history so Up recalls it.
    # Enter is a macro: _llm_enter runs first and rebinds \C-x\C-m to either
    # accept-line (normal line) or a no-op (chat line) before readline reads
    # that second key. Same trick atuin uses.
    _llm_enter() {
      if [[ $READLINE_LINE != '?'* ]]; then
        bind '"\C-x\C-m": accept-line'
        return
      fi
      bind '"\C-x\C-m": redraw-current-line'
      local line=$READLINE_LINE q sess p
      READLINE_LINE= READLINE_POINT=0
      history -s "$line"
      # bash wipes the visible line before running a bind -x widget, so
      # reprint the prompt and the question to keep the chat readable. The
      # wipe only clears the prompt's last line, so reprint just that line.
      p=''${PS1@P}
      p=''${p##*$'\n'}
      printf '%s%s\n' "''${p//[$'\001\002']/}" "$line"
      q=''${line#?}
      q=''${q#"''${q%%[! ]*}"}
      if [ -z "$q" ]; then
        _llm_sid=
        printf '\e[2m· new chat\e[0m\n\n'
        return
      fi
      # "?/model opus" switches this shell's model (any claude --model value);
      # bare "?/model" shows the current one. Mid-chat switches keep context.
      if [[ $q == /model* ]]; then
        q=''${q#/model}
        q=''${q// /}
        [ -n "$q" ] && _llm_model=$q
        printf '\e[2m· model: %s\e[0m\n\n' "''${_llm_model:-haiku}"
        return
      fi
      if [ -n "$_llm_sid" ]; then
        sess=(--resume "$_llm_sid")
      else
        _llm_sid=$(cat /proc/sys/kernel/random/uuid)
        sess=(--session-id "$_llm_sid")
      fi
      local filter='
        if .type == "stream_event" then
          if .event.type == "content_block_delta" and .event.delta.type == "text_delta" then .event.delta.text
          elif .event.type == "content_block_start" and .event.content_block.type == "thinking" then "\u001b[2m· thinking\u001b[0m\n"
          else empty end
        elif .type == "assistant" then
          .message.content[]
          | if .type == "tool_use" then
              "\u001b[2m· \(.name) \((.input.command // .input.file_path // .input.pattern // .input.url // .input.query // "") | tostring | gsub("\n"; " ") | .[0:100])\u001b[0m\n"
            elif .type == "text" then "\n"
            else empty end
        elif .type == "result" and .subtype != "success" then "\u001b[31m· \(.subtype)\u001b[0m\n"
        else empty end'
      printf '\e[2m· starting (%s)\e[0m\n' "''${_llm_model:-haiku}"
      /run/current-system/sw/bin/claude -p --model "''${_llm_model:-haiku}" --permission-mode auto \
        "''${sess[@]}" --output-format stream-json --verbose --include-partial-messages \
        --append-system-prompt "You are chatting with the user in their bash terminal. Replies print as plain text: be concise, no markdown headers or tables. Recent shell history: $(history 6 | head -5 | cut -c8- | tr '\n' ';')" \
        "$q" 2>/dev/null | jq -j --unbuffered "$filter"
      [ "''${PIPESTATUS[0]}" = 0 ] || printf '\e[31m· claude failed (bare ? = new chat)\e[0m\n'
      echo # blank line before the next prompt, like PS1 gives normal commands
    }
    bind -x '"\C-x\C-g": _llm_enter'
    bind '"\C-m": "\C-x\C-g\C-x\C-m"'

    # Tab -> fzf picker over bash's normal completions (lincheney/fzf-tab-completion).
    # A single match is inserted without opening fzf (-1); no match does nothing (-0).
    source ${pkgs.fetchFromGitHub {
      owner = "lincheney";
      repo = "fzf-tab-completion";
      rev = "7014e0a7cd68fe3530e2f58c45740d17e98f05b8";
      hash = "sha256-qxHvd91QOv4LATikWGaL4AqEM52volP8TCYXhpZKtsA=";
    }}/bash/fzf-bash-completion.sh
    bind -x '"\t": fzf_bash_completion'

    # Ctrl-F -> fzf over every directory below $PWD; the pick is inserted at the
    # cursor (quoted), so `cd ` + Ctrl-F + pick + Enter jumps there. Esc inserts nothing.
    # If the word before the cursor is a dir (`cd ~/`), search there instead and
    # append the pick to that word.
    _fzf_dir() {
      local left=''${READLINE_LINE:0:READLINE_POINT} tok base d
      tok=''${left##*[[:space:]]}
      base=''${tok/#\~/$HOME}
      if [[ -n $tok && -d $base ]]; then
        left=''${left:0:''${#left}-''${#tok}}
        [[ $tok == */ ]] || tok+=/
      else
        tok= base=.
      fi
      d=$(fd --type d --hidden --exclude .git --base-directory "$base" | fzf --height 40% --reverse) || return
      printf -v d '%q' "$d"
      d=$tok$d
      READLINE_LINE=$left$d''${READLINE_LINE:READLINE_POINT}
      READLINE_POINT=$((''${#left} + ''${#d}))
    }
    bind -x '"\C-f": _fzf_dir'

    # ocw [name]: opencode in a fresh git worktree, like `cw` for Claude.
    # Worktree lives outside the repo (no untracked noise) on branch oc/<name>
    # off HEAD. On exit it is removed if nothing changed; kept otherwise.
    ocw() {
      local top name dir base
      top=$(git rev-parse --show-toplevel) || return
      name=''${1:-$(date +%m%d-%H%M%S)}
      dir=$HOME/.local/share/oc-worktrees/$(basename "$top")/$name
      base=$(git -C "$top" rev-parse HEAD) || return
      git -C "$top" worktree add -b "oc/$name" "$dir" HEAD || return
      (cd "$dir" && opencode)
      if [ -z "$(git -C "$dir" status --porcelain)" ] &&
         [ "$(git -C "$dir" rev-parse HEAD)" = "$base" ]; then
        git -C "$top" worktree remove "$dir" && git -C "$top" branch -D "oc/$name" >/dev/null
        printf '\e[2m· worktree removed (no changes)\e[0m\n'
      else
        printf '\e[2m· worktree kept: %s (branch oc/%s)\e[0m\n' "$dir" "$name"
      fi
    }
  '';

  # Auto-enter a project's dev shell on cd (reads .envrc → `use flake`).
  # nix-direnv caches the shell so re-entry is instant.
  programs.direnv = {
    enable = true;
    nix-direnv.enable = true;
  };

  # Shell history in SQLite with a fuzzy TUI on Ctrl-R / Up. Its bash widgets
  # bind via \C-x\C-_ macro chains, so they don't collide with the Enter
  # (_llm_enter), Tab (fzf completion) or Ctrl-F binds in initExtra above.
  # Local-only until `atuin login`/`atuin register` is run for sync.
  programs.atuin = {
    enable = true;
    settings.update_check = false; # nix manages the version
    # atuin 18.21 binds "?" to Atuin AI, which swallows the "? question"
    # Claude chat in initExtra (_llm_enter).
    flags = [ "--disable-ai" ];
  };
}
