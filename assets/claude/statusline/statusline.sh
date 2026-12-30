#!/usr/bin/env bash
# Claude Code status line: renders the oh-my-posh theme and hands it the
# values that Claude Code's own data does not give, or not reliably:
#   CLAUDE_IDLE          time since the session transcript last changed (1m and up)
#   CLAUDE_GIT_CHANGES   uncommitted lines in the current folder's repo, as "+12 -3"
#   CLAUDE_PR_HIDE       1 when GitHub says the session's pull request is not open
#   CLAUDE_SCOPED_NAME   weekly limit that applies only to the session's model
#   CLAUDE_SCOPED_PCT    (the "Fable" row in Settings > Usage): its name, percent
#   CLAUDE_SCOPED_RESET  used and reset time
theme="${CLAUDE_STATUSLINE_THEME:-$HOME/.config/ohmyposh/claude.omp.json}"
# oh-my-posh comes from PATH, else from the shell role's folder or Homebrew's.
PATH="$PATH:$HOME/.local/bin:/opt/homebrew/bin:/usr/local/bin"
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

# Claude Code only passes the 5-hour and all-models weekly limits. The limit
# for one model lives in Claude Code's own usage cache, an internal file whose
# format may change: the segment is simply left out when the file is missing,
# older than an hour, has no limit for this model, or jq is not installed.
scoped_name="" scoped_pct="" scoped_reset=""
usage_cache="$HOME/.claude/usage-cache.json"
model=$(field display_name)
if [ -n "$model" ] && [ -f "$usage_cache" ] && command -v jq >/dev/null 2>&1; then
  scoped=$(jq -r --arg model "$model" --argjson now "$(date +%s)" '
    select((.fetchedAt // 0) / 1000 > $now - 3600)
    | [.data.limits[]?
        | select(.kind == "weekly_scoped" and .scope.model.display_name != null)
        | select(.scope.model.display_name as $name
            | $model | ascii_downcase | startswith($name | ascii_downcase))][0]
    | select(. != null)
    | [.scope.model.display_name, (.percent | tostring), (.resets_at // "")] | join("|")
  ' "$usage_cache" 2>/dev/null)
  if [ -n "$scoped" ]; then
    IFS='|' read -r scoped_name scoped_pct scoped_reset <<EOT
$scoped
EOT
  fi
fi

printf '%s' "$input" |
  CLAUDE_IDLE="$idle" CLAUDE_GIT_CHANGES="$changes" CLAUDE_PR_HIDE="$pr_hide" \
    CLAUDE_SCOPED_NAME="$scoped_name" CLAUDE_SCOPED_PCT="$scoped_pct" CLAUDE_SCOPED_RESET="$scoped_reset" \
    oh-my-posh claude --config "$theme"
