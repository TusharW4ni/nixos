# Interactive Zsh configuration: aliases, PATH guards, helper functions,
# fzf completion/directory widgets, and inline `? question` Claude terminal chat.
{ pkgs, theme, ... }:
let
  fzfTabCompletion = pkgs.fetchFromGitHub {
    owner = "lincheney";
    repo = "fzf-tab-completion";
    rev = "7014e0a7cd68fe3530e2f58c45740d17e98f05b8";
    hash = "sha256-qxHvd91QOv4LATikWGaL4AqEM52volP8TCYXhpZKtsA=";
  };
in
{
  # Not the login shell, but it writes ~/.profile, which greetd sources to give
  # Hyprland home.sessionVariables and home.sessionPath.
  programs.bash.enable = true;

  programs.zsh = {
    enable = true;
    defaultKeymap = "emacs"; # EDITOR=nvim makes zsh pick vi keys otherwise
    autosuggestion.enable = true; # Right / End accepts
    syntaxHighlighting.enable = true;

    shellAliases = {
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

    initContent = ''
      # /etc/zshrc bound Home/End/Delete before defaultKeymap switched keymaps; redo.
      . /etc/zinputrc

      # Same as bash: allow pasted `# comments`, pass unmatched globs through.
      setopt interactive_comments no_nomatch

      # Prompt: amber ❯ (red after a failure); path and git branch on the right,
      # plus the hostname over SSH. In a linked worktree the path is the main
      # checkout's, followed by ⑂<worktree>: the real one is too long to fit.
      autoload -Uz vcs_info add-zsh-hook
      add-zsh-hook precmd vcs_info
      zstyle ':vcs_info:git:*' formats ' %b'
      _prompt_path() {
        local -a g # toplevel, git dir, common git dir, path below toplevel
        local p
        _prompt_path='%~'
        g=("''${(@f)$(git rev-parse --path-format=absolute --show-toplevel --git-dir --git-common-dir --show-prefix 2>/dev/null)}")
        [[ $g[2] == "$g[3]" ]] && return
        p=''${g[3]:h}/$g[4]
        p="''${(D)p%/} ⑂''${g[1]:t}"
        _prompt_path=''${p//\%/%%}
      }
      add-zsh-hook precmd _prompt_path
      setopt prompt_subst
      PROMPT='%(?.%F{${theme.colors.warn}}.%F{${theme.colors.crit}})❯%f '
      RPROMPT='%F{${theme.colors.fgMuted}}''${SSH_CONNECTION:+%m }%F{${theme.colors.fg}}''${_prompt_path}%F{${theme.colors.fgMuted}}''${vcs_info_msg_0_}%f'

      # Ensure imperative bin dirs are on PATH in interactive non-login shells too
      # (home.sessionPath only runs once per login session via hm-session-vars.sh).
      for _dir in "$HOME/.bun/bin" "$HOME/.local/bin"; do
        case ":$PATH:" in
          *":$_dir:"*) ;;
          *) export PATH="$_dir:$PATH" ;;
        esac
      done
      unset _dir

      # n -> `nvim .` with no args, `nvim <args>` otherwise.
      n() {
        if [ "$#" -eq 0 ]; then nvim .; else nvim "$@"; fi
      }

      # ghe -> view a GitHub issue in a readonly markdown nvim buffer.
      # `-` (stdin) must precede `-c` commands or nvim opens an empty buffer.
      ghe() {
        gh issue view "$@" | nvim -R - -c 'set ft=markdown buftype=nofile'
      }

      # ocw [name] -> opencode in a fresh git worktree (`oc/<name>`), auto-cleaned if unchanged.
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

      # "? question" + Enter: stream a Claude Code chat reply inline in zsh.
      # Bare "?" starts a new session; "?/model <name>" switches model mid-chat.
      _llm_enter() {
        if [[ $BUFFER != '?'* ]]; then
          zle accept-line
          return
        fi
        local line=$BUFFER q recent
        local -a sess
        recent=$(fc -ln -5 2>/dev/null | tr '\n' ';')
        print -sr -- "$line"
        POSTDISPLAY= # drop the ghost suggestion, or it stays as if typed
        zle -R
        zle -I # keep the typed line on screen, print below it
        BUFFER=
        q=''${line#\?}
        q=''${q#"''${q%%[! ]*}"}
        if [ -z "$q" ]; then
          _llm_sid=
          printf '\e[2m· new chat\e[0m\n'
          return
        fi
        if [[ $q == /model* ]]; then
          q=''${q#/model}; q=''${q// /}
          [ -n "$q" ] && _llm_model=$q
          printf '\e[2m· model: %s\e[0m\n' "''${_llm_model:-haiku}"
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
          --append-system-prompt "You are chatting with the user in their zsh terminal. Replies print as plain text: be concise, no markdown headers or tables. Recent shell history: $recent" \
          "$q" </dev/null 2>/dev/null | jq -j --unbuffered "$filter"
        [ "''${pipestatus[1]}" = 0 ] || printf '\e[31m· claude failed (bare ? = new chat)\e[0m\n'
      }
      zle -N _llm_enter
      bindkey '^M' _llm_enter

      # Tab -> fzf picker over zsh completions.
      source ${fzfTabCompletion}/zsh/fzf-zsh-completion.sh
      bindkey '^I' fzf_completion

      # Ctrl-F -> fzf directory picker below $PWD (or below token before cursor).
      _fzf_dir() {
        local left=$LBUFFER tok base d
        tok=''${left##*[[:space:]]}
        base=''${tok/#\~/$HOME}
        if [[ -n $tok && -d $base ]]; then
          left=''${left%"$tok"}
          [[ $tok == */ ]] || tok+=/
        else
          tok= base=.
        fi
        d=$(fd --type d --hidden --exclude .git --base-directory "$base" | fzf --height 40% --reverse) &&
          LBUFFER=$left$tok''${(q)d}
        zle reset-prompt
      }
      zle -N _fzf_dir
      bindkey '^F' _fzf_dir
    '';
  };
}
