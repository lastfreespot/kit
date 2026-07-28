# gswt — git worktrees under <repo>/.claude/worktrees/, tracked by git-spice.
#
#   gswt add <name>       worktree + branch on fresh origin/<trunk>, tracked in gs
#   gswt rm [-f] [<name>] remove worktree + delete branch (no name = the one you're in)
#   gswt list             worktrees under the worktree dir ('*' = dirty)
#   gswt cd [<name>]      jump to a worktree (no name = main worktree)
#
# GSWT_DIR overrides the worktree dir (repo-relative, default .claude/worktrees).
# Optional per-repo hooks, run as `zsh <hook> <worktree-path> <name>`:
#   <repo>/.claude/worktree-setup.zsh      after add
#   <repo>/.claude/worktree-teardown.zsh   before rm

gswt() {
  emulate -L zsh

  local cmd=$1
  (( $# )) && shift

  case $cmd in
    add)       _gswt_add "$@" ;;
    rm)        _gswt_rm "$@" ;;
    list|ls)   _gswt_list "$@" ;;
    cd)        _gswt_cd "$@" ;;
    ""|-h|--help)
      print "usage: gswt add <name> | rm [-f] [<name>] | list | cd [<name>]" ;;
    *)
      print -u2 "gswt: unknown subcommand: $cmd"
      return 2 ;;
  esac
}

# main worktree root, even when called from inside a linked worktree
_gswt_root() {
  local common
  common=$(git rev-parse --path-format=absolute --git-common-dir) || return 1
  print -r -- ${common:h}
}

_gswt_base() {
  print -r -- ${1:A}/${GSWT_DIR:-.claude/worktrees}
}

# trunk per git-spice, falling back to the remote's default branch
_gswt_trunk() {
  local root=$1 trunk
  trunk=$(git -C "$root" cat-file -p refs/spice/data:repo 2>/dev/null \
          | sed -n 's/.*"trunk"[[:space:]]*:[[:space:]]*"\([^"]*\)".*/\1/p')
  if [[ -z $trunk ]]; then
    trunk=$(git -C "$root" symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null)
    trunk=${trunk#origin/}
  fi
  [[ -n $trunk ]] || return 1
  print -r -- $trunk
}

_gswt_hook() {
  local root=$1 kind=$2 wt=$3 name=$4
  local hook=$root/.claude/worktree-$kind.zsh
  [[ -f $hook ]] || return 0
  print "gswt: running $hook"
  zsh "$hook" "$wt" "$name" || print -u2 "gswt: $kind hook exited non-zero"
}

_gswt_add() {
  local name=$1
  if [[ -z $name ]]; then
    print -u2 "usage: gswt add <branch-name>"
    return 2
  fi
  if ! git check-ref-format --branch "$name" >/dev/null 2>&1; then
    print -u2 "gswt add: invalid branch name: $name"
    return 2
  fi
  if ! command -v gs >/dev/null 2>&1; then
    print -u2 "gswt add: git-spice (gs) not found on PATH"
    return 1
  fi

  local root
  root=$(_gswt_root) || return 1
  if ! git -C "$root" rev-parse --verify --quiet refs/spice/data >/dev/null; then
    print -u2 "gswt add: repo not initialized for git-spice — run 'gs repo init'"
    return 1
  fi

  local wt=$(_gswt_base "$root")/$name
  if [[ -d $wt ]]; then
    print "gswt add: worktree exists, entering $wt"
    cd "$wt"
    return 0
  fi

  local trunk
  if ! trunk=$(_gswt_trunk "$root"); then
    print -u2 "gswt add: cannot determine trunk"
    return 1
  fi

  git -C "$root" fetch --quiet origin "$trunk" || return 1
  # fast-forward the local trunk ref too: pure ref update, no merge, no checkout.
  # Keeps gs's recorded base hash equal to origin/<trunk>, so restacks stay sane.
  git -C "$root" fetch --quiet origin "$trunk:$trunk" 2>/dev/null \
    || print -u2 "gswt add: local $trunk left as-is; worktree still based on origin/$trunk"

  # --no-track: otherwise the branch's upstream becomes origin/<trunk>
  git -C "$root" worktree add --no-track -b "$name" "$wt" "origin/$trunk" || return 1

  if ! gs -C "$wt" --no-prompt branch track "$name" --base "$trunk"; then
    print -u2 "gswt add: worktree created but 'gs branch track' failed — fix it in $wt"
    cd "$wt"
    return 1
  fi

  _gswt_hook "$root" setup "$wt" "$name"
  cd "$wt"
}

_gswt_rm() {
  local force=0
  while [[ $1 == -* ]]; do
    case $1 in
      -f|--force) force=1; shift ;;
      *) print -u2 "gswt rm: unknown flag: $1"; return 2 ;;
    esac
  done

  local root
  root=$(_gswt_root) || return 1
  local base=$(_gswt_base "$root")

  local wt
  if [[ -n $1 ]]; then
    wt=$base/$1
  else
    local git_dir common
    git_dir=$(git rev-parse --path-format=absolute --git-dir) || return 1
    common=$(git rev-parse --path-format=absolute --git-common-dir) || return 1
    if [[ ${git_dir:A} == ${common:A} ]]; then
      print -u2 "gswt rm: you're in the main worktree — pass a name"
      return 2
    fi
    wt=$(git rev-parse --show-toplevel) || return 1
  fi
  wt=${wt:A}

  if [[ $wt != $base/* ]]; then
    print -u2 "gswt rm: refusing — $wt is not under $base"
    return 2
  fi
  if [[ ! -d $wt ]]; then
    print -u2 "gswt rm: no such worktree: $wt"
    return 1
  fi
  if ! git -C "$root" worktree list --porcelain | grep -qx -- "worktree $wt"; then
    print -u2 "gswt rm: $wt is not a registered worktree"
    return 1
  fi

  local name=${wt#$base/}
  local branch trunk
  branch=$(git -C "$wt" symbolic-ref --short HEAD 2>/dev/null)
  trunk=$(_gswt_trunk "$root") || return 1

  _gswt_hook "$root" teardown "$wt" "$name"

  local dirty
  dirty=$(git -C "$wt" status --porcelain)
  if [[ -n $dirty ]] && (( ! force )); then
    print -u2 "gswt rm: $wt is not clean:"
    print -u2 -- "$dirty"
    print -u2 "gswt rm: pass -f to discard"
    return 1
  fi

  if [[ -n $branch && $branch != $trunk ]]; then
    local lost
    if git -C "$root" show-ref --verify --quiet "refs/remotes/origin/$branch"; then
      lost=$(git -C "$root" rev-list --count "origin/$branch..$branch")
    else
      lost=$(git -C "$root" rev-list --count "$trunk..$branch")
    fi
    if (( lost > 0 )) && (( ! force )); then
      print -u2 "gswt rm: $branch has $lost commit(s) not on the remote — pass -f to delete anyway"
      return 1
    fi
  fi

  # step out before the directory disappears
  if [[ ${PWD:A} == $wt || ${PWD:A} == $wt/* ]]; then
    cd "$root"
  fi

  local -a rmflags
  (( force )) && rmflags=(--force)
  git -C "$root" worktree remove "${rmflags[@]}" "$wt" || return 1

  if [[ -n $branch && $branch != $trunk ]]; then
    gs -C "$root" --no-prompt branch delete "$branch" --force \
      || print -u2 "gswt rm: worktree removed but branch $branch survived"
  else
    print "gswt rm: kept branch ${branch:-(detached)}"
  fi

  git -C "$root" worktree prune
}

_gswt_list() {
  local root
  root=$(_gswt_root) || return 1
  local base=$(_gswt_base "$root")

  # never name a local `path` here: it's tied to $PATH, so `local path` empties it
  local line wt branch
  git -C "$root" worktree list --porcelain | while IFS= read -r line; do
    case $line in
      "worktree "*) wt=${line#worktree } ;;
      "branch "*)   branch=${${line#branch }#refs/heads/} ;;
      "")           _gswt_list_row "$base" "$wt" "$branch"; wt=; branch= ;;
    esac
  done
}

_gswt_list_row() {
  local base=$1 wt=$2 branch=$3
  [[ -n $wt && ${wt:A} == $base/* ]] || return 0
  local mark=
  [[ -n $(git -C "$wt" status --porcelain 2>/dev/null) ]] && mark=" *"
  printf "%-40s %s%s\n" "${${wt:A}#$base/}" "${branch:-(detached)}" "$mark"
}

_gswt_cd() {
  local root
  root=$(_gswt_root) || return 1

  if [[ -z $1 ]]; then
    cd "$root"
    return 0
  fi

  local wt=$(_gswt_base "$root")/$1
  if [[ ! -d $wt ]]; then
    print -u2 "gswt cd: no such worktree: $1"
    return 1
  fi
  cd "$wt"
}

_gswt() {
  local -a subcmds
  subcmds=(
    'add:worktree + gs-tracked branch on fresh trunk'
    'rm:remove worktree and delete its branch'
    'list:list worktrees'
    'cd:jump to a worktree'
  )

  if (( CURRENT == 2 )); then
    _describe -t commands 'gswt subcommand' subcmds
    return
  fi

  case ${words[2]} in
    rm|cd)
      local common base
      common=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || return 1
      base=${common:h}/${GSWT_DIR:-.claude/worktrees}
      local -a names
      names=(${base}/*(N/:t))
      (( $#names )) && _describe -t worktrees 'worktree' names
      ;;
  esac
}

# Completion is registered here rather than shipped as a separate _gswt file in fpath, so
# this file works sourced from anywhere, at any point in .zshrc.
if (( $+functions[compdef] )); then
  compdef _gswt gswt
else
  # compinit hasn't run yet; it will before the first prompt.
  _gswt_register_completion() {
    (( $+functions[compdef] )) && compdef _gswt gswt
    add-zsh-hook -d precmd _gswt_register_completion
    unfunction _gswt_register_completion
  }
  autoload -Uz add-zsh-hook
  add-zsh-hook precmd _gswt_register_completion
fi
