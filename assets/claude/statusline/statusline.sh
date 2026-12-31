#!/usr/bin/env bash
# Claude Code status line: renders the oh-my-posh theme and hands it the
# values that Claude Code's own data does not give, or not reliably:
#   CLAUDE_IDLE          time since the session transcript last changed (1m and up)
#   CLAUDE_GIT_CHANGES   uncommitted lines in the current folder's repo, as "+12 -3"
#   CLAUDE_PR_HIDE       1 when GitHub says the session's pull request is not open
#   CLAUDE_SCOPED_NAME   weekly limit that applies only to the session's model
#   CLAUDE_SCOPED_PCT    (the "Fable" row in Settings > Usage): its name, percent
#   CLAUDE_SCOPED_RESET  used and reset time
#   CLAUDE_SCOPED_AGE    how old that figure is, as "5h" or "2d" (an hour and up)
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
  # GNU stat first: on Linux `stat -f` means the filesystem and prints its
  # details before failing, which would end up in the number. BSD stat (macOS)
  # rejects -c without printing anything.
  modified=$(stat -c %Y "$transcript" 2>/dev/null || stat -f %m "$transcript" 2>/dev/null)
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
cache_dir="${TMPDIR:-/tmp}/claude-statusline"
pr_hide=""
url=$(field url)
case "$url" in
https://github.com/*/pull/*)
  if command -v gh >/dev/null 2>&1; then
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
# for one model is read from Claude Code's own config file, where it keeps the
# figures of its last usage request under "cachedUsageUtilization". That key is
# internal and undocumented, so its format may change.
#
# Claude Code rewrites the key only when /usage runs, so run it here every 5
# minutes, in the background and never waited on. Run this way it makes no
# model request and costs nothing, and --safe-mode keeps hooks, plugins and
# MCP servers out of it. Only for subscribers, the only ones with rate limits.
# If it stops working, the last figure is kept until that week's reset and
# its age is passed along once it is an hour old. The theme falls back to the
# all-models weekly limit when the key is missing, has no limit for this
# model, holds a figure from a week that has ended, or jq is not installed.
case "$input" in
*'"rate_limits"'*)
  stamp="$cache_dir/usage-refresh"
  if command -v claude >/dev/null 2>&1 && [ -z "$(find "$stamp" -mmin -5 2>/dev/null)" ]; then
    (
      mkdir -p "$cache_dir" && touch "$stamp" && cd "$cache_dir" || exit
      claude -p /usage --safe-mode --no-session-persistence &
      job=$!
      (sleep 60 && kill "$job") &
      watchdog=$!
      wait "$job"
      kill "$watchdog"
    ) </dev/null >/dev/null 2>&1 &
  fi
  ;;
esac
scoped_name="" scoped_pct="" scoped_reset="" scoped_age=""
claude_config="${CLAUDE_CONFIG_DIR:-$HOME}/.claude.json"
model=$(field display_name)
if [ -n "$model" ] && [ -f "$claude_config" ] && command -v jq >/dev/null 2>&1; then
  scoped=$(jq -r --arg model "$model" --argjson now "$(date +%s)" '
    .cachedUsageUtilization // empty
    | (($now - (.fetchedAtMs // 0) / 1000) | floor) as $age
    | [.utilization.limits[]?
        | select(.kind == "weekly_scoped" and .scope.model.display_name != null)
        | select(.scope.model.display_name as $name
            | $model | ascii_downcase | startswith($name | ascii_downcase))][0]
    | select(. != null)
    | (try (.resets_at | sub("\\.[0-9]+"; "") | sub("(\\+00:00|Z)$"; "Z") | fromdateiso8601)
       catch null) as $reset
    # A reset time that cannot be read: trust the figure for a week at most.
    | select(if $reset then $reset > $now else $age < 604800 end)
    | [.scope.model.display_name, (.percent | tostring), (.resets_at // ""),
       (if $age >= 86400 then "\($age / 86400 | floor)d"
        elif $age >= 3600 then "\($age / 3600 | floor)h"
        else "" end)] | join("|")
  ' "$claude_config" 2>/dev/null)
  if [ -n "$scoped" ]; then
    IFS='|' read -r scoped_name scoped_pct scoped_reset scoped_age <<EOT
$scoped
EOT
  fi
fi

printf '%s' "$input" |
  CLAUDE_IDLE="$idle" CLAUDE_GIT_CHANGES="$changes" CLAUDE_PR_HIDE="$pr_hide" \
    CLAUDE_SCOPED_NAME="$scoped_name" CLAUDE_SCOPED_PCT="$scoped_pct" CLAUDE_SCOPED_RESET="$scoped_reset" \
    CLAUDE_SCOPED_AGE="$scoped_age" \
    oh-my-posh claude --config "$theme"
