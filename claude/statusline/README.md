# statusline

Status line for [Claude Code](https://claude.com/claude-code): path, branch, diff stats, model,
context use, rate limits.

```
~/code/api (main ⚡ +12 -3 ?1) · Fable 5.2 · ██░░░ 42% · ⏱ session:12% week:55%
```

| Part | Meaning |
|---|---|
| `⚡ +12 -3 ?1` | dirty tree: lines added, lines deleted, untracked files |
| `██░░░ 42%` | context window used |
| `session` / `week` | 5-hour and 7-day rate limits used, when Claude Code reports them |

Needs `jq` and git. Without `jq` the line reads `statusline: jq missing`.

## Multi-repo roots

Start Claude Code in a directory that is not a repo itself and the line lists the repos
directly under it that the session edited and left dirty, each with its own stats:

```
~/code · Fable 5.2 · ██░░░ 42% · api +12 -3, web ?1
```

The edited paths come from the session transcript, so this costs one `jq` pass over it per
refresh.

## Wire it up

In `~/.claude/settings.json`:

```json
"statusLine": { "type": "command", "command": "sh ~/.local/share/kit/claude/statusline/statusline.sh" }
```

The installer prints this line with the path of your checkout. It never edits `settings.json`:
Claude Code rewrites that file itself. To unwire, drop the key.
