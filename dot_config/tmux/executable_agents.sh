#!/usr/bin/env bash
# Agent radar: maps the Claude sessions from `workspace sessions --json` onto tmux panes.
#
#   agents.sh status   status-bar text (counts by state); also tags each window with
#                      @agent = blocked|done|error|idle|working (most urgent pane wins)
#   agents.sh list     rows for the picker: pane_id, state, name, location, project
#   agents.sh pick     fzf popup with a live preview; enter jumps to the pane
#   agents.sh next     jump to the next session waiting on you (cycles)
#
# A session is matched to the pane whose shell is an ancestor of its claude pid.
# Sessions running outside tmux are listed with location "outside tmux".

set -u
command -v workspace >/dev/null 2>&1 || exit 0
command -v jq >/dev/null 2>&1 || exit 0

RED='#f38ba8' YELLOW='#f9e2af' GREEN='#a6e3a1'

# rank \t state \t pane_id \t window_id \t location \t name \t project
rows() {
  awk -F'\t' '
    FILENAME == ARGV[1] { parent[$1] = $2; next }
    FILENAME == ARGV[2] { pane[$1] = $2 "\t" $3 "\t" $4; next }
    {
      pid = $1; state = $2; name = $3; project = $4
      rank = (state == "blocked" || state == "done" || state == "error") ? 0 \
           : (state == "idle") ? 1 : (state == "working") ? 3 : 2
      where = "-\t-\toutside tmux"
      for (p = pid; p != "" && p > 1; p = parent[p]) if (p in pane) { where = pane[p]; break }
      printf "%d\t%s\t%s\t%s\t%s\n", rank, state, where, name, project
    }
  ' <(ps -A -o pid=,ppid= | awk '{ print $1 "\t" $2 }') \
    <(tmux list-panes -a -F '#{pane_pid}	#{pane_id}	#{window_id}	#{session_name}:#{window_index}.#{pane_index}') \
    <(workspace sessions --json 2>/dev/null \
        | jq -r '.sessions[] | select(.background | not) | [.pid, .status, .name, (.project // "")] | @tsv') \
  | sort -t$'\t' -k1,1n -k5,5
}

cmd_status() {
  local data
  data=$(rows)
  # Tag windows: lowest rank (most urgent) per window; clear windows without agents.
  local want
  want=$(awk -F'\t' '$4 != "-" && (!($4 in r) || $1 < r[$4]) { r[$4] = $1; s[$4] = $2 }
                     END { for (w in s) print w "\t" s[w] }' <<<"$data")
  tmux list-windows -a -F '#{window_id}	#{@agent}' | while IFS=$'\t' read -r win cur; do
    new=$(awk -F'\t' -v w="$win" '$1 == w { print $2 }' <<<"$want")
    [ "$new" = "$cur" ] && continue
    if [ -n "$new" ]; then tmux set -w -t "$win" @agent "$new"; else tmux set -wu -t "$win" @agent; fi
  done

  awk -F'\t' -v r="$RED" -v y="$YELLOW" -v g="$GREEN" '
    $1 == 0 { b++ } $1 == 1 { i++ } $1 == 3 { w++ }
    END {
      out = ""
      if (b) out = out sprintf("#[fg=%s]●%d ", r, b)
      if (i) out = out sprintf("#[fg=%s]●%d ", y, i)
      if (w) out = out sprintf("#[fg=%s]●%d ", g, w)
      sub(/ $/, "", out); print (out == "" ? "-" : out)
    }' <<<"$data"
}

cmd_list() {
  rows | awk -F'\t' '
    { col = ($1 == 0) ? "\033[31m" : ($1 == 1) ? "\033[33m" : ($1 == 3) ? "\033[32m" : "\033[90m"
      printf "%s\t%s%-8s\033[0m\t%-40s\t%-22s\t%s\n", $3, col, $2, substr($6, 1, 40), $5, $7 }'
}

jump() {
  local pane=$1
  [ "$pane" = "-" ] || [ -z "$pane" ] && return 1
  tmux switch-client -t "$pane" \; select-window -t "$pane" \; select-pane -t "$pane"
}

cmd_pick() {
  local self sel
  self=$(cd "$(dirname "$0")" && pwd)/$(basename "$0")
  sel=$(cmd_list | fzf --height=100% --ansi --delimiter=$'\t' --with-nth=2.. --no-sort \
          --header=$'enter: jump · ctrl-r: refresh\nred = needs you · yellow = turn done · green = working' \
          --bind "ctrl-r:reload($self list)" \
          --preview '[ {1} = - ] && echo "Runs outside tmux." || tmux capture-pane -ep -t {1} | tail -n "$FZF_PREVIEW_LINES"' \
          --preview-window 'down,60%,border-top') || exit 0
  jump "$(cut -f1 <<<"$sel")" || tmux display-message "That session runs outside tmux"
}

cmd_next() {
  local cur panes next
  cur=$(tmux display -p '#{pane_id}')
  panes=$(rows | awk -F'\t' '$1 <= 1 && $3 != "-" { print $3 }')
  [ -z "$panes" ] && { tmux display-message "No agent is waiting on you"; return; }
  # The pane after the current one in the list, wrapping to the first.
  next=$(awk -v c="$cur" 'NR == 1 { first = $0 } found && !out { out = $0 } $0 == c { found = 1 }
                          END { print (out != "" ? out : first) }' <<<"$panes")
  jump "$next"
}

case "${1:-status}" in
  status) cmd_status ;;
  list)   cmd_list ;;
  pick)   cmd_pick ;;
  next)   cmd_next ;;
  *) echo "usage: $0 status|list|pick|next" >&2; exit 2 ;;
esac
