#!/bin/sh
# Jump to a project's builder window, starting the builder first if needed.
# Starting goes through `workspace builder`, which uses the tmux launcher
# (workspace-launch.sh) and refuses to start a builder that is already live.
# Usage: workspace-builder.sh [project]   (no arg → fzf picker)

SESSION="workspaces"
command -v workspace >/dev/null 2>&1 || { tmux display-message "workspace CLI not installed"; exit 0; }

find_win() {
  tmux list-windows -t "=$SESSION" -F '#{window_id} #{@ws_project}' 2>/dev/null \
    | awk -v p="$1" '$2 == p { print $1; exit }'
}

project="$1"
if [ -z "$project" ]; then
  open=$(tmux list-windows -t "=$SESSION" -F '#{@ws_project}' 2>/dev/null)
  project=$(workspace list-projects | cut -d: -f1 \
    | while read -r p; do
        if printf '%s\n' "$open" | grep -qx "$p"; then echo "● $p"; else echo "  $p"; fi
      done \
    | fzf --height=100% --prompt="builder> " --header="● = already open" \
    | sed 's/^..//') || exit 0
fi
[ -n "$project" ] || exit 0

win=$(find_win "$project")
if [ -z "$win" ]; then
  out=$(cd "$HOME/workspaces" && workspace builder "$project" 2>&1)
  win=$(find_win "$project")
fi

if [ -z "$win" ]; then
  # Builder is live somewhere outside the workspaces session; workspace says where.
  tmux display-message "$(printf '%s' "$out" | tail -1)"
elif [ -n "$TMUX" ]; then
  tmux switch-client -t "$win"
else
  tmux attach-session -t "$win"
fi
