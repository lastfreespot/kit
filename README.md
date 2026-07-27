# kit

Personal laptop tooling. Sourced straight out of this checkout, so `git pull` is the update
path — no symlinks, no install step to re-run.

| Tool | What |
|---|---|
| [`gswt`](zsh/gswt) | git worktrees wired to [git-spice](https://github.com/abhinav/git-spice) |

## Install

```zsh
fpath+=(~/lastfreespot/kit/zsh/completions)   # before compinit
source ~/lastfreespot/kit/zsh/gswt/gswt.zsh
```

`./install.zsh` prints those lines; `./install.zsh --write` appends the missing ones to
`~/.zshrc`.
