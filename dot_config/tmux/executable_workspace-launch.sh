#!/bin/sh
# Session launcher for the `workspace` CLI (LAUNCHER="custom" in its workspace.conf):
#   LAUNCHER_CMD="<home>/.config/tmux/workspace-launch.sh {name} {dir} {claude}"
# Opens the Claude session as a background window in the "workspaces" tmux session,
# named and tagged (@ws_project) after the project, and flashes a message.
# workspace only calls a launcher when that session is not already live.
#
# Usage: workspace-launch.sh <name> <dir> <claude argv...>

SESSION="workspaces"
name=$1 dir=$2
shift 2
here=$(cd "$(dirname "$0")" && pwd)

# No workspaces session yet: create the hub (which starts the manager itself).
if ! tmux has-session -t "=$SESSION" 2>/dev/null; then
  "$here/workspace-session.sh" --no-attach
  if [ "$name" = "manager" ]; then
    echo "manager started in the tmux hub: tmux attach -t $SESSION"
    exit 0
  fi
fi

win=$(tmux new-window -d -t "=$SESSION:" -n "$name" -c "$dir" -P -F '#{window_id}' -- "$@") || exit 1
tmux set-option -w -t "$win" @ws_project "$name"
tmux select-pane -t "$win" -T "$name"

where=$(tmux display -p -t "$win" '#{session_name}:#{window_index}')
tmux display-message "󰚩 $name started in $where (prefix b to jump)" 2>/dev/null
echo "$name started in tmux window $where"
