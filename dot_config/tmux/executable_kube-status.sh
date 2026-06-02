#!/usr/bin/env bash
# Renders "context:namespace" for the tmux status bar.
# Calls kubectl directly (no `cd` into the pane's cwd, unlike the tmux-kubectx
# plugin) so the segment never goes blank when a pane's directory is gone.

kubectl=/opt/homebrew/bin/kubectl
[ -x "$kubectl" ] || kubectl=kubectl

ctx=$("$kubectl" config current-context 2>/dev/null)
[ -z "$ctx" ] && exit 0

ns=$("$kubectl" config view --minify -o 'jsonpath={..namespace}' 2>/dev/null)
printf '%s:%s' "$ctx" "${ns:-default}"
