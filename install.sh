#!/bin/sh
# Install kit: point .zshrc at a checkout of this repo.
#
#   sh -c "$(curl -fsSL https://raw.githubusercontent.com/lastfreespot/kit/main/install.sh)"
#
# Re-run the same line to update. Run it from a local checkout instead
# (sh path/to/kit/install.sh) and it wires .zshrc to that checkout, untouched.
#
# The installer manages exactly one directory, ~/.local/share/kit: it clones and
# fast-forwards there. Anywhere else it only ever writes the .zshrc line.
# KIT_DIR overrides the location.
set -eu

REPO=${KIT_REPO:-https://github.com/lastfreespot/kit}
MANAGED=${XDG_DATA_HOME:-$HOME/.local/share}/kit
RC=${ZDOTDIR:-$HOME}/.zshrc

# $0 is this script's path when run from a file, and sh/-/dash under `curl | sh`.
SELF=
case ${0:-} in
  install.sh|*/install.sh) SELF=$(CDPATH= cd -- "$(dirname -- "$0")" && pwd -P) ;;
esac
[ -n "$SELF" ] && [ -f "$SELF/zsh/gswt/gswt.zsh" ] || SELF=

DIR=${KIT_DIR:-${SELF:-$MANAGED}}
LINE="source $DIR/zsh/gswt/gswt.zsh"

# The installer only fast-forwards a directory it picked itself.
OWNED=0
[ -z "${KIT_DIR:-}" ] && [ -z "$SELF" ] && OWNED=1

command -v git >/dev/null 2>&1 || { echo "kit: git is required" >&2; exit 1; }

if [ ! -d "$DIR" ]; then
  echo "kit: cloning into $DIR"
  git clone --quiet "$REPO" "$DIR"
elif [ "$OWNED" = 1 ]; then
  echo "kit: updating $DIR"
  git -C "$DIR" pull --ff-only --quiet || {
    echo "kit: can't fast-forward $DIR — keeping the version already there." >&2
    echo "kit: to start over: rm -rf $DIR, then re-run this installer." >&2
  }
else
  echo "kit: using $DIR as-is"
fi

[ -f "$DIR/zsh/gswt/gswt.zsh" ] || { echo "kit: $DIR is not a kit checkout" >&2; exit 1; }

if [ -f "$RC" ] && grep -qF -- "$LINE" "$RC"; then
  echo "kit: already sourced from $RC"
else
  if [ -f "$RC" ] && grep -q -- 'kit/zsh/gswt/gswt.zsh' "$RC"; then
    echo "kit: warning — $RC already sources gswt from elsewhere:" >&2
    grep -n -- 'kit/zsh/gswt/gswt.zsh' "$RC" >&2
  fi
  printf '%s\n' "$LINE" >> "$RC"
  echo "kit: added to $RC"
fi

# Claude Code rewrites its settings.json itself, so the installer only says what to add.
STATUSLINE=$DIR/claude/statusline/statusline.sh
SETTINGS=$HOME/.claude/settings.json
if [ -f "$SETTINGS" ] && grep -qF -- "$STATUSLINE" "$SETTINGS"; then
  echo "kit: status line already set in $SETTINGS"
elif [ -f "$STATUSLINE" ]; then
  cat <<EOF
kit: for the Claude Code status line (needs jq), add to $SETTINGS:
  "statusLine": { "type": "command", "command": "sh '$STATUSLINE'" }
EOF
fi

cat <<EOF

start a new shell:  exec zsh
uninstall:          drop the source line from $RC$([ "$DIR" = "$MANAGED" ] && echo ", then rm -rf $DIR")
EOF
