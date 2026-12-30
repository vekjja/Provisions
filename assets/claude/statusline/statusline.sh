#!/usr/bin/env bash
# Claude Code status line: renders the oh-my-posh theme and hands it three
# values that Claude Code's own data does not give reliably:
#   CLAUDE_IDLE         time since the session transcript last changed (1m and up)
#   CLAUDE_GIT_CHANGES  uncommitted lines in the current folder's repo, as "+12 -3"
#   CLAUDE_PR_HIDE      1 when GitHub says the session's pull request is not open
theme="${CLAUDE_STATUSLINE_THEME:-$HOME/.config/ohmyposh/claude.omp.json}"
input=$(cat)

# String value of a JSON key. Enough for the plain paths and URLs read here.
field() {
  printf '%s' "$input" | sed -n 's/.*"'"$1"'"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p' | head -n 1
}

idle=""
transcript=$(field transcript_path)
if [ -n "$transcript" ] && [ -f "$transcript" ]; then
  modified=$(stat -f %m "$transcript" 2>/dev/null || stat -c %Y "$transcript" 2>/dev/null)
  if [ -n "$modified" ]; then
    s=$(($(date +%s) - modified))
    if [ "$s" -ge 3600 ]; then
      idle="$((s / 3600))h $((s % 3600 / 60))m"
    elif [ "$s" -ge 60 ]; then
      idle="$((s / 60))m"
    fi
  fi
fi

# Staged and unstaged changes against HEAD. Untracked files are not counted.
changes=""
dir=$(field current_dir)
[ -n "$dir" ] || dir=$(field cwd)
if [ -n "$dir" ] && [ -d "$dir" ]; then
  shortstat=$(git --no-optional-locks -C "$dir" diff --shortstat HEAD 2>/dev/null)
  if [ -n "$shortstat" ]; then
    added=$(printf '%s' "$shortstat" | sed -n 's/.* \([0-9][0-9]*\) insertion.*/\1/p')
    removed=$(printf '%s' "$shortstat" | sed -n 's/.* \([0-9][0-9]*\) deletion.*/\1/p')
    changes="+${added:-0} -${removed:-0}"
  fi
fi

# Claude Code can keep reporting a pull request after it merges or closes, so
# ask GitHub. The answer is cached for 5 minutes and refreshed in the
# background, so the status line never waits on the network. Until GitHub has
# answered once, or when gh is missing, the pull request is shown.
pr_hide=""
url=$(field url)
case "$url" in
https://github.com/*/pull/*)
  if command -v gh >/dev/null 2>&1; then
    cache_dir="${TMPDIR:-/tmp}/claude-statusline"
    cache="$cache_dir/pr-$(printf '%s' "$url" | tr -c 'A-Za-z0-9' '_')"
    state=$(cat "$cache" 2>/dev/null)
    if [ -z "$(find "$cache" -mmin -5 2>/dev/null)" ]; then
      (
        mkdir -p "$cache_dir" &&
          fresh=$(gh pr view "$url" --json state -q .state 2>/dev/null) &&
          [ -n "$fresh" ] && printf '%s' "$fresh" >"$cache.$$" && mv "$cache.$$" "$cache"
      ) </dev/null >/dev/null 2>&1 &
    fi
    if [ -n "$state" ] && [ "$state" != "OPEN" ]; then
      pr_hide=1
    fi
  fi
  ;;
esac

printf '%s' "$input" |
  CLAUDE_IDLE="$idle" CLAUDE_GIT_CHANGES="$changes" CLAUDE_PR_HIDE="$pr_hide" \
    "$HOME/.local/bin/oh-my-posh" claude --config "$theme"
