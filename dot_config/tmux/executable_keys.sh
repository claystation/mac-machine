#!/usr/bin/env bash
# prefix ?: fuzzy-search every key binding (prefix, no-prefix and copy mode).
# Bindings with a note (bind -N) show the note; the rest show their command.

prefix=$(tmux show -gv prefix)
{
  tmux list-keys -aN -T prefix | sed "s/^/  /"
  tmux list-keys -aN -T root | grep -v -E '(Mouse|Wheel|DoubleClick|TripleClick|SecondClick)' \
    | sed -E "s/^${prefix} /no-prefix /; s/^/  /"
  tmux list-keys -aN -T copy-mode-vi | sed -E "s/^${prefix} /copy-mode /; s/^/  /"
} | sed -E 's/^  //' \
  | fzf --height=100% --prompt='keys> ' --no-sort --header="prefix = $prefix · type to filter · esc to close" \
        --bind 'enter:ignore'
