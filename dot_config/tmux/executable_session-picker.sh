#!/usr/bin/env bash
# prefix S: one fzf list of
#   open tmux sessions          → switch
#   ~/workspaces/Projects/*     → open/jump to its builder window
#   ~/projects/*, zoxide dirs   → attach to (or create) a session named after the dir
# ctrl-x kills the selected session.

here=$(cd "$(dirname "$0")" && pwd)
self="$here/$(basename "$0")"

list() {
  tmux list-sessions -F '#{session_name}	#{session_windows}	#{?session_attached,●,○}' \
    | grep -Ev "^(scratch|ask)	" \
    | awk -F'\t' '{ printf "session\t%s\t\033[34m%s session\033[0m  %s  \033[90m(%s win)\033[0m\n", $1, $3, $1, $2 }'

  if command -v workspace >/dev/null 2>&1 && [ -d "$HOME/workspaces/Projects" ]; then
    for d in "$HOME"/workspaces/Projects/*/; do
      p=$(basename "$d")
      printf 'builder\t%s\t\033[35m󰚩 builder\033[0m  %s\n' "$p" "$p"
    done
  fi

  {
    [ -d "$HOME/projects" ] && find "$HOME/projects" -mindepth 1 -maxdepth 1 -type d
    command -v zoxide >/dev/null 2>&1 && zoxide query -l 2>/dev/null | head -40
  } | grep -v -x -e "$HOME" | grep -v '/workspaces/Projects/' | awk '!seen[$0]++' \
    | while read -r d; do
        printf 'dir\t%s\t\033[32m dir\033[0m      %s\n' "$d" "${d/#$HOME/~}"
      done
}

preview() {
  case "$1" in
    session) tmux capture-pane -ep -t "=$2:" 2>/dev/null ;;
    builder) sed -n '1,60p' "$HOME/workspaces/Projects/$2/CLAUDE.md" 2>/dev/null ;;
    dir)     /bin/ls -1p "$2" 2>/dev/null; git -C "$2" log --oneline -5 2>/dev/null ;;
  esac
}

case "${1:-}" in
  --list)    list; exit ;;
  --preview) preview "$2" "$3"; exit ;;
esac

sel=$(list | fzf --height=100% --ansi --delimiter=$'\t' --with-nth=3 --prompt='go> ' \
        --header='enter: open · ctrl-x: kill session · ctrl-r: refresh' \
        --bind "ctrl-x:execute-silent([ {1} = session ] && tmux kill-session -t ={2})+reload($self --list)" \
        --bind "ctrl-r:reload($self --list)" \
        --preview "$self --preview {1} {2}" --preview-window 'right,55%') || exit 0

kind=$(cut -f1 <<<"$sel")
target=$(cut -f2 <<<"$sel")

case "$kind" in
  session) tmux switch-client -t "=$target" ;;
  builder) exec "$here/workspace-builder.sh" "$target" ;;
  dir)
    name=$(basename "$target" | tr '.:' '__')
    tmux has-session -t "=$name" 2>/dev/null || tmux new-session -d -s "$name" -c "$target"
    tmux switch-client -t "=$name"
    ;;
esac
