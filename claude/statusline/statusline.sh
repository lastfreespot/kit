#!/bin/sh
# Claude Code status line

input=$(cat)

command -v jq > /dev/null 2>&1 || { printf 'statusline: jq missing\n'; exit 0; }

cwd=$(echo "$input" | jq -r '.workspace.current_dir // .cwd // ""')
model=$(echo "$input" | jq -r '.model.display_name // ""')
used=$(echo "$input" | jq -r '.context_window.used_percentage // empty')
rate_5h=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')
rate_7d=$(echo "$input" | jq -r '.rate_limits.seven_day.used_percentage // empty')
transcript_path=$(echo "$input" | jq -r '.transcript_path // ""')

# Short path from ~
short_path=$(echo "$cwd" | sed "s|^$HOME|~|")

# Git info
git_branch=""
git_dirty=""
git_diff=""
if [ -n "$cwd" ] && git -C "$cwd" rev-parse --git-dir > /dev/null 2>&1; then
  git_branch=$(git -C "$cwd" --no-optional-locks symbolic-ref --short HEAD 2>/dev/null)
  if [ -n "$(git -C "$cwd" --no-optional-locks status --porcelain 2>/dev/null)" ]; then
    git_dirty=" ⚡"
    # Git diff stat (unstaged + staged + untracked)
    stat_unstaged=$(git -C "$cwd" --no-optional-locks diff --shortstat 2>/dev/null)
    stat_staged=$(git -C "$cwd" --no-optional-locks diff --cached --shortstat 2>/dev/null)
    ins_u=$(echo "$stat_unstaged" | sed -n 's/.* \([0-9]*\) insertion.*/\1/p')
    del_u=$(echo "$stat_unstaged" | sed -n 's/.* \([0-9]*\) deletion.*/\1/p')
    ins_s=$(echo "$stat_staged" | sed -n 's/.* \([0-9]*\) insertion.*/\1/p')
    del_s=$(echo "$stat_staged" | sed -n 's/.* \([0-9]*\) deletion.*/\1/p')
    ins=$(( ${ins_u:-0} + ${ins_s:-0} ))
    del=$(( ${del_u:-0} + ${del_s:-0} ))
    # Count untracked files
    untracked=$(git -C "$cwd" --no-optional-locks ls-files --others --exclude-standard "$cwd" 2>/dev/null | wc -l | tr -d ' ')
    parts=""
    if [ "$ins" -gt 0 ]; then parts="\033[32m+${ins}\033[0m"; fi
    if [ "$del" -gt 0 ]; then parts="${parts} \033[31m-${del}\033[0m"; fi
    if [ "$untracked" -gt 0 ]; then parts="${parts} \033[33m?${untracked}\033[0m"; fi
    if [ -n "$parts" ]; then
      git_diff=" ${parts}"
    fi
  fi
fi

# A cwd that is not a repo itself is treated as a multi-repo root
is_multi_repo=false
if [ -n "$cwd" ] && ! git -C "$cwd" rev-parse --git-dir > /dev/null 2>&1; then
  is_multi_repo=true
fi

# For multi-repo root: get session-touched repos from transcript, then git stats
dirty_repos=""
if [ "$is_multi_repo" = true ] && [ -n "$transcript_path" ] && [ -f "$transcript_path" ]; then
  # Repos touched this session (from transcript edit tool calls): the first
  # path component under cwd. Matched in jq, so cwd is never read as a regex.
  session_repos=$(jq -r --arg root "$cwd/" '
    select(.type == "assistant") |
    .message.content[]? |
    select(.type == "tool_use") |
    select(.name == "Write" or .name == "Edit" or .name == "str_replace_based_edit_tool" or .name == "create_file" or .name == "str_replace") |
    (.input.file_path // .input.path // empty) |
    select(type == "string" and startswith($root)) |
    ltrimstr($root) | split("/")[0]
  ' "$transcript_path" 2>/dev/null | sort -u)

  # For each touched repo, check actual git dirty state
  for repo in $session_repos; do
    d="$cwd/$repo"
    [ -d "$d/.git" ] || continue
    porcelain=$(git -C "$d" --no-optional-locks status --porcelain 2>/dev/null | head -1)
    [ -z "$porcelain" ] && continue
    stat_u=$(git -C "$d" --no-optional-locks diff --shortstat 2>/dev/null)
    stat_s=$(git -C "$d" --no-optional-locks diff --cached --shortstat 2>/dev/null)
    iu=$(echo "$stat_u" | sed -n 's/.* \([0-9]*\) insertion.*/\1/p')
    du=$(echo "$stat_u" | sed -n 's/.* \([0-9]*\) deletion.*/\1/p')
    is=$(echo "$stat_s" | sed -n 's/.* \([0-9]*\) insertion.*/\1/p')
    ds=$(echo "$stat_s" | sed -n 's/.* \([0-9]*\) deletion.*/\1/p')
    ri=$(( ${iu:-0} + ${is:-0} ))
    rd=$(( ${du:-0} + ${ds:-0} ))
    ut=$(git -C "$d" --no-optional-locks ls-files --others --exclude-standard 2>/dev/null | wc -l | tr -d ' ')
    parts=""
    if [ "$ri" -gt 0 ]; then parts="\033[32m+${ri}\033[0m"; fi
    if [ "$rd" -gt 0 ]; then parts="${parts} \033[31m-${rd}\033[0m"; fi
    if [ "$ut" -gt 0 ]; then parts="${parts} \033[33m?${ut}\033[0m"; fi
    dirty_repos="${dirty_repos}${repo}|${parts}
"
  done
fi

# Build the line
printf '\033[1;34m%s\033[0m' "$short_path"

if [ -n "$git_branch" ]; then
  printf ' (\033[32m%s\033[0m%s%b)' "$git_branch" "$([ -n "$git_dirty" ] && printf '\033[33m%s\033[0m' "$git_dirty")" "$git_diff"
fi

if [ -n "$model" ]; then
  printf ' · \033[36m%s\033[0m' "$model"
fi

if [ -n "$used" ]; then
  pct=$(printf '%.0f' "$used")
  # 5-segment progress bar
  filled=$((pct / 20))
  empty=$((5 - filled))
  if [ "$pct" -ge 80 ]; then
    color="\033[1;31m"
  elif [ "$pct" -ge 50 ]; then
    color="\033[1;33m"
  else
    color="\033[1;32m"
  fi
  bar=""
  i=0; while [ $i -lt $filled ]; do bar="${bar}█"; i=$((i+1)); done
  i=0; while [ $i -lt $empty ];  do bar="${bar}░"; i=$((i+1)); done
  printf " · ${color}${bar}\033[0m \033[2m%s%%\033[0m" "$pct"
fi

# Rate limits
if [ -n "$rate_5h" ]; then
  rl_pct=$(printf '%.0f' "$rate_5h")
  if [ "$rl_pct" -ge 80 ]; then
    rl_color="\033[1;31m"
  elif [ "$rl_pct" -ge 50 ]; then
    rl_color="\033[1;33m"
  else
    rl_color="\033[36m"
  fi
  printf " · ${rl_color}⏱ session:%s%%\033[0m" "$rl_pct"
fi

if [ -n "$rate_7d" ]; then
  wk_pct=$(printf '%.0f' "$rate_7d")
  if [ "$wk_pct" -ge 80 ]; then
    wk_color="\033[1;31m"
  elif [ "$wk_pct" -ge 50 ]; then
    wk_color="\033[1;33m"
  else
    wk_color="\033[36m"
  fi
  printf " ${wk_color}week:%s%%\033[0m" "$wk_pct"
fi

# Context-aware: multi-repo shows per-repo +/- stats
if [ "$is_multi_repo" = true ] && [ -n "$dirty_repos" ]; then
  printf ' ·'
  first=1
  echo "$dirty_repos" | while IFS='|' read -r repo parts; do
    [ -z "$repo" ] && continue
    if [ "$first" = 1 ]; then first=0; else printf ','; fi
    printf ' \033[35m%s\033[0m' "$repo"
    if [ -n "$parts" ]; then printf ' %b' "$parts"; fi
  done
fi

printf '\n'
