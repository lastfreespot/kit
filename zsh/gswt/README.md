# gswt

Git worktrees under `<repo>/.claude/worktrees/<name>`, each with a branch tracked by
[git-spice](https://github.com/abhinav/git-spice).

```
gswt add <name>        worktree + branch on fresh origin/<trunk>, tracked in gs
gswt rm [-f] [<name>]  remove worktree, delete branch (no name = the one you're in)
gswt list              worktrees under the worktree dir ('*' = dirty)
gswt cd [<name>]       jump to a worktree (no name = main worktree)
```

Needs zsh, git ≥ 2.31 (`--path-format`), `gs` on PATH, and `gs repo init` in the repo.

## What `add` does

1. Fetches `origin/<trunk>`, then fast-forwards the local trunk ref via
   `fetch origin <trunk>:<trunk>` — a ref update, no merge, no checkout. This keeps gs's
   recorded base hash equal to `origin/<trunk>`, so a later restack doesn't replay your
   commits onto a stale base. Fails harmlessly when trunk is checked out somewhere or has
   diverged; the worktree is based on `origin/<trunk>` either way.
2. `git worktree add --no-track`. Without `--no-track` the new branch's upstream becomes
   `origin/<trunk>`, so `git status` reads "ahead of origin/<trunk>" and a reflex `git pull`
   merges trunk into your branch.
3. `gs branch track <name> --base <trunk>`, then the setup hook, then `cd`.

Trunk comes from gs's own state (`refs/spice/data:repo`) with `origin/HEAD` as fallback, so
`staging`-trunk and `main`-trunk repos both work unconfigured.

## Guards on `rm`

- Bare `gswt rm` in the main worktree refuses — you must name a target.
- The resolved path must sit under the worktree dir (resolved with `:A`, so symlinks and
  `../` can't escape) and be a registered worktree.
- Dirty tree, or commits missing from the remote, → refuses and prints what's in the way.
  `-f` overrides both.
- The trunk branch is never deleted, only its worktree. That's what protects a long-lived
  worktree parked on `main`.
- It `cd`s you to the main worktree first, because `git worktree remove` will happily delete
  the directory you're standing in and leave your shell on a dead cwd.

Removing a worktree does not untrack its branch in gs, so `rm` runs `gs branch delete` too.

## Hooks

Optional, per repo, both invoked as `zsh <hook> <worktree-path> <name>`:

| Hook | When |
|---|---|
| `<repo>/.claude/worktree-setup.zsh` | after `add`, before the `cd` |
| `<repo>/.claude/worktree-teardown.zsh` | before `rm` removes anything |

Missing hook = no-op; a non-zero exit warns and continues. Teardown deliberately runs before
the clean check: `git worktree remove` refuses on untracked files, so hook-created symlinks
have to go there or every teardown needs `-f`. See [examples](examples).

Symlink config, not installed dependencies: a virtualenv or `node_modules` keeps paths back to
the checkout it was created in, so a shared one makes the worktree run the main checkout's code
while you edit the worktree's. Install fresh in the worktree instead.

## Config

`GSWT_DIR` — worktree dir relative to the repo root, default `.claude/worktrees`. Hooks are
always read from `.claude/`.
