#!/usr/bin/env zsh
# Example setup hook. Copy to <repo>/.claude/worktree-setup.zsh and edit.
# $1 = new worktree path, $2 = worktree/branch name.
emulate -L zsh

wt=$1
main=$(git -C "$wt" rev-parse --path-format=absolute --git-common-dir) || exit 1
main=${main:h}

# Gitignored config the worktree can share with the main checkout.
for f in .env .envrc; do
  [[ -f $main/$f && ! -e $wt/$f ]] && ln -s "$main/$f" "$wt/$f"
done

# See ../README.md on sharing dependency dirs.
