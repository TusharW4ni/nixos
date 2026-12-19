# Interactive Bash configuration: aliases, PATH guards, helper functions,
# fzf completion/directory widgets, and inline `? question` Claude terminal chat.
{ pkgs, ... }:
let
  fzfTabCompletion = pkgs.fetchFromGitHub {
    owner = "lincheney";
    repo = "fzf-tab-completion";
    rev = "7014e0a7cd68fe3530e2f58c45740d17e98f05b8";
    hash = "sha256-qxHvd91QOv4LATikWGaL4AqEM52volP8TCYXhpZKtsA=";
  };
in
{
  programs.bash = {
    enable = true;

    # Written AFTER bash's interactive guard so PATH is ready.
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

    initExtra = ''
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

      # "? question" + Enter: stream a Claude Code chat reply inline in bash.
      # Bare "?" starts a new session; "?/model <name>" switches model mid-chat.
      _llm_enter() {
        if [[ $READLINE_LINE != '?'* ]]; then
          bind '"\C-x\C-m": accept-line'
          return
        fi
        bind '"\C-x\C-m": redraw-current-line'
        local line=$READLINE_LINE q sess p
        READLINE_LINE= READLINE_POINT=0
        history -s "$line"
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
        if [[ $q == /model* ]]; then
          q=''${q#/model}; q=''${q// /}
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
        echo
      }
      bind -x '"\C-x\C-g": _llm_enter'
      bind '"\C-m": "\C-x\C-g\C-x\C-m"'

      # Tab -> fzf picker over bash completions.
      source ${fzfTabCompletion}/bash/fzf-bash-completion.sh
      bind -x '"\t": fzf_bash_completion'

      # Ctrl-F -> fzf directory picker below $PWD (or below token before cursor).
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
    '';
  };
}
