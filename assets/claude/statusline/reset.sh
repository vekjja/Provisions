#!/usr/bin/env bash
# Point Claude Code's status line at statusline.sh (oh-my-posh theme plus idle
# time, uncommitted git changes and an open-PR check). Run by /statusline-reset
# and by the claude role. Says "unchanged" and leaves settings.json alone when
# it is already set.
set -euo pipefail
settings="$HOME/.claude/settings.json"
script="$HOME/.claude/statusline/statusline.sh"
theme="$HOME/.config/ohmyposh/claude.omp.json"
[ -x "$script" ] || { echo "missing $script"; exit 1; }
[ -f "$theme" ] || { echo "missing $theme"; exit 1; }
# Same lookup as statusline.sh: PATH first, then the shell role's and Homebrew's folders.
PATH="$PATH:$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin"
command -v oh-my-posh >/dev/null 2>&1 || { echo "missing oh-my-posh (not on PATH, in ~/.local/bin or in Homebrew)"; exit 1; }

# refreshInterval keeps the clock and the idle timer ticking while a session sits.
want=$(jq -cn --arg c "$script" '{"type":"command","command":$c,"refreshInterval":30}')
mkdir -p "$(dirname "$settings")"
[ -f "$settings" ] || echo '{}' >"$settings"
if [ "$(jq -cS '.statusLine // null' "$settings")" = "$(printf '%s' "$want" | jq -cS .)" ]; then
  echo "statusLine unchanged:"
  jq '.statusLine' "$settings"
  exit 0
fi

cp "$settings" "$settings.bak-$(date +%Y%m%d%H%M%S)"
tmp=$(mktemp)
jq --argjson s "$want" '.statusLine = $s' "$settings" >"$tmp"
cat "$tmp" >"$settings"
rm -f "$tmp"
echo "statusLine restored:"
jq '.statusLine' "$settings"
