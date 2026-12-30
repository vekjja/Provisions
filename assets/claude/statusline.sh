#!/usr/bin/env bash
# Claude Code status line: oh-my-posh theme, plus CLAUDE_IDLE = time since the
# session transcript last changed (shown by the theme once it reaches a minute).
theme="${CLAUDE_STATUSLINE_THEME:-$HOME/.config/ohmyposh/claude.omp.json}"
input=$(cat)
idle=""
p=$(printf '%s' "$input" | sed -n 's/.*"transcript_path"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1)
if [ -n "$p" ] && [ -f "$p" ]; then
  m=$(stat -f %m "$p" 2>/dev/null || stat -c %Y "$p" 2>/dev/null)
  if [ -n "$m" ]; then
    s=$(( $(date +%s) - m ))
    if [ "$s" -ge 3600 ]; then idle="$((s / 3600))h $((s % 3600 / 60))m"
    elif [ "$s" -ge 60 ]; then idle="$((s / 60))m"
    fi
  fi
fi
printf '%s' "$input" | CLAUDE_IDLE="$idle" "$HOME/.local/bin/oh-my-posh" claude --config "$theme"
