#!/usr/bin/env zsh
# Example teardown hook. Copy to <repo>/.claude/worktree-teardown.zsh and edit.
# $1 = worktree path, $2 = worktree/branch name.
#
# Undo whatever the setup hook created: `git worktree remove` refuses on untracked
# files, so leftover symlinks would make every teardown need -f.
emulate -L zsh

wt=$1

for f in .env .envrc; do
  [[ -L $wt/$f ]] && rm "$wt/$f"
done
