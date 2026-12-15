#!/bin/sh
# Create (or attach to) the "workspaces" session with a hub window:
#   left:  manager (claude in ~/workspaces, resumes last session)
#   right: workspace dashboard
# Builders get their own windows via the tmux launcher (workspace-launch.sh).
# Usage: workspace-session.sh [--no-attach]

SESSION="workspaces"
DIR="$HOME/workspaces"

if ! tmux has-session -t "=$SESSION" 2>/dev/null; then
  left=$(tmux new-session -d -s "$SESSION" -n hub -c "$DIR" -P -F '#{pane_id}')
  right=$(tmux split-window -h -l 60% -t "$left" -c "$DIR" -P -F '#{pane_id}')

  # The default launcher runs claude in this pane, instead of the tmux launcher
  # opening yet another window.
  tmux send-keys -t "$left" 'WORKSPACE_LAUNCHER=default workspace manager' C-m
  tmux send-keys -t "$right" 'workspace dashboard' C-m
  tmux select-pane -t "$left" -T manager
  tmux set-option -w -t "$left" @ws_project hub
fi

[ "$1" = "--no-attach" ] && exit 0

if [ -n "$TMUX" ]; then
  tmux switch-client -t "=$SESSION:hub"
else
  tmux attach-session -t "=$SESSION:hub"
fi
