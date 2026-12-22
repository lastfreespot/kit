# kit

Personal laptop tooling.

| Tool | What |
|---|---|
| [`gswt`](zsh/gswt) | git worktrees wired to [git-spice](https://github.com/abhinav/git-spice) |
| [`statusline`](claude/statusline) | Claude Code status line: branch, diff stats, context, rate limits |

## Install

```zsh
sh -c "$(curl -fsSL https://raw.githubusercontent.com/lastfreespot/kit/main/install.sh)"
```

Clones to `~/.local/share/kit` and adds one `source` line to `.zshrc`. Same line updates.
`KIT_DIR=...` puts it elsewhere; the script prints how to uninstall, and the line to paste into
`~/.claude/settings.json` for the status line.

Already have the repo checked out to work on it? Run the script from there — it points `.zshrc`
at your checkout and leaves its git state alone:

```zsh
sh ~/lastfreespot/kit/install.sh
```

`~/.local/share/kit` is the only directory the installer fast-forwards. Everywhere else it
clones if nothing is there yet, and otherwise touches nothing but `.zshrc`.

Prefer to do it yourself, or already have a plugin manager:

```zsh
git clone https://github.com/lastfreespot/kit ~/.kit
echo 'source ~/.kit/zsh/gswt/gswt.zsh' >> ~/.zshrc

antidote bundle lastfreespot/kit path:zsh/gswt                          # .zsh_plugins.txt
zinit ice pick"zsh/gswt/gswt.plugin.zsh"; zinit light lastfreespot/kit
```

Position in `.zshrc` doesn't matter — each tool registers its own completion, so there's no
`compinit` ordering to respect. oh-my-zsh can't fetch remote plugins; use one of the above.
