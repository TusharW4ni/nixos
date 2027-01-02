# NixOS Configuration

Declarative NixOS + Home Manager flake for **`nixos-vivobook`** (daily-driver Hyprland laptop) and **`latitude7490`** (headless Tailscale server).

---

## Where Is Everything? (Quick Map)

| Want to change… | Go here |
|---|---|
| **User CLI / desktop packages** | `home/packages.nix` |
| **System-wide packages (both hosts)** | `hosts/common/default.nix` |
| **Single-package fast bumps & overrides** (`claude-code`, `neovim`) | `overlays/default.nix` (inputs in `flake.nix`) |
| **Local patches** (`waybar`, `hyprlock`) | `pkgs/` |
| **Host-specific OS config & modules** | `hosts/nixos-vivobook/default.nix` or `hosts/latitude7490/default.nix` |
| **Shared OS modules** (boot, audio, networking, secrets, docker, …) | `modules/system/` |
| **Desktop OS modules** (Hyprland, fonts, greetd, steam, wivrn, displaylink) | `modules/desktop/` |
| **Zsh aliases, PATH, fzf widgets, `?` Claude chat** | `home/shell/zsh.nix` |
| **Declarative user programs** (`git`, `gh`, `opencode`, `hex`, `direnv`, `atuin`) | `home/programs.nix` |
| **Custom CLI scripts on PATH** (`nixos-switch`, `devices`, `scan`, `claude`) | `home/scripts.nix` + `home/scripts/` |
| **Neovim config** (plain Lua, applies without a rebuild) | `home/editor/lua/config/init.lua` |
| **Neovim package** | `home/editor/default.nix` |
| **Previous Nixvim config** (not imported, for reference) | `home/editor.bak/` |
| **Hyprland look, monitors, autostart** | `home/hypr/main.lua` |
| **Hyprland keybinds & window/workspace modes** | `home/hypr/binds.lua` + `home/hypr/workspaces.lua` |
| **Waybar modules & CSS** | `home/desktop/waybar.nix` + `home/desktop/waybar-style.nix` |
| **Notifications & Quickshell banners/pane** | `home/desktop/notifications.nix` + `home/quickshell/{shell,Card}.qml` |
| **Daily standup Slack DM** (weekday timer, `standup` CLI, hub entry) | `home/desktop/standup.nix` + `home/standup/standup.py` |
| **Main launcher (Switchblade, Super+Space)** | `home/desktop/switchblade.nix` |
| **Second launcher (Vicinae, Alt+Space) / Terminal (Ghostty) / Yazi** | `home/desktop/{vicinae,terminal,yazi}.nix` |
| **Browser inside Ghostty (`terminal-browser`)** | `home/desktop/terminal-browser.nix` |
| **Claude Code system hooks** (herdr reopens Claude panes after a reboot) | `modules/system/claude-code.nix` + `home/scripts/claude-herdr-resume.py` |
| **OBS Studio (recording defaults)** | `home/desktop/obs.nix` |
| **Settings hub (Super+A) / idle, lock, nightlight** | `home/desktop/hub.nix` + `home/desktop/power.nix` + `home/hub/` |
| **Desktop colors, fonts, cursor, Waybar RTMIN signals** | `lib/theme.nix` |

---

## Repository Structure

```
nixos-config/
├── flake.nix                  # Inputs + mkHost builder for nixos-vivobook & latitude7490
├── overlays/default.nix       # claude-code and neovim nightly
├── lib/theme.nix              # Single source of truth: pure-black palette, fonts, cursor, Waybar signals
├── hosts/
│   ├── common/default.nix     # Shared OS modules, tushar user, systemPackages, nix.gc
│   ├── nixos-vivobook/        # Daily driver delta: Hyprland desktop, battery, memory, VA-API, APFS, Tailscale SSH
│   └── latitude7490/          # Headless server delta: OpenSSH, lid-close ignore on AC
├── modules/
│   ├── system/                # boot, networking, locale, keyd, audio, printing, bluetooth, secrets, docker, syncthing, nix-ld, battery, memory, gdrive
│   └── desktop/               # session (greetd), fonts, hyprland, steam, wivrn, displaylink
├── home/
│   ├── tushar.nix             # Shared HM entrypoint (imports packages, programs, scripts, shell, editor)
│   ├── packages.nix           # User packages (all hosts)
│   ├── programs.nix           # git, gh, lazygit, opencode, hex, direnv, atuin, claude.slice
│   ├── scripts.nix            # Custom PATH scripts (`nixos-switch`, `devices`, `scan`, `claude`)
│   ├── hosts/                 # vivobook.nix (full desktop stack) & latitude.nix (headless)
│   ├── shell/                 # zsh.nix, omp.nix
│   ├── editor/                # Neovim: default.nix (package), lua/ (config, linked live)
│   ├── desktop/               # hyprland, terminal, waybar (+ waybar-style), notifications, vicinae, hub, power, yazi, rclone
│   ├── hypr/                  # main.lua, workspaces.lua, binds.lua, hub.lua
│   ├── quickshell/            # shell.qml, Card.qml
│   ├── hub/                   # lib.sh, hub.sh
│   └── scripts/               # Standalone shell scripts (nixos-switch, notif, dnd, media, mic, svc, shot, ql)
├── pkgs/                      # Local patches (waybar, hyprlock)
├── secrets/                   # agenix encrypted secrets (tushar-pw, rclone-gdrive)
└── tests/                     # Shell unit tests (media-test.sh, hub-test.sh)
```

---

## Host Matrix

| Concern | `nixos-vivobook` | `latitude7490` |
|---|---|---|
| Base OS (`hosts/common`) | Yes | Yes |
| Desktop (`home/hosts/vivobook.nix`, Hyprland, Waybar, Quickshell, Vicinae, Yazi, Rclone) | Yes | No (headless) |
| Laptop hardware (`battery`, `memory`, `gdrive`, Intel VA-API, APFS, `nix.optimise`) | Yes | No |
| Peripherals & VR (`steam`, `wivrn`, `displaylink`) | Yes | No |
| SSH | Tailscale interface only (`tailscale0:22`) | OpenSSH enabled on firewall |
| Lid close on AC | Default suspend | Ignored (stays reachable over Tailscale) |
| Passwordless sudo for `tushar` | Yes | No |
| `system.stateVersion` | `26.05` | `25.05` |

---

## Common Workflows

### Apply, Dry-Run, or Diff Changes (`nixos-switch` / `ns`)

`nixos-switch` (aliased to `ns`) auto-detects the current host via `hostname`:

```bash
ns                          # Rebuild + switch current host, auto-commit & push
ns --dry                    # Dry-activate (preview service restarts, no commit)
ns -d, ns --diff            # Build + show package diff vs /run/current-system
ns --no-commit              # Switch without committing/pushing to git
ns --host latitude7490      # Explicitly target a host
```

Manual Nix commands (work on either host):

```bash
nix eval .#nixosConfigurations.<host>.config.system.build.toplevel.drvPath
nixos-rebuild build --flake .#<host>
sudo nixos-rebuild dry-activate --flake .#<host>
sudo nixos-rebuild switch --flake .#<host>
sudo nixos-rebuild switch --rollback
```

### Bump Packages Without Updating All of Nixpkgs

```bash
ns -u llm-agents            # Bump claude-code, omp, opencode, pi, herdr*, collie
ns -u neovim                # Bump Neovim nightly only
ns -u                       # Bump everything (all flake inputs)
```

### Run Unit Tests

```bash
bash tests/media-test.sh
bash tests/hub-test.sh
```

### Add a New Custom Shell Script

1. Place the script at `home/scripts/<name>.sh`.
2. Wrap it with `pkgs.writeShellApplication` (declaring explicit `runtimeInputs`) in `home/scripts.nix` (or the owning `home/desktop/*.nix` module) and add it to `home.packages`.

### Active Workarounds (`ponytail:` comments)

Search `# ponytail:` for temporary overrides and their exact removal triggers.
