#!/usr/bin/env zsh
# Show the lines that load kit. --write appends the missing ones to ~/.zshrc.
emulate -L zsh

kit=${0:A:h}
rc=$HOME/.zshrc
lines=(
  "fpath+=($kit/zsh/completions)"
  "source $kit/zsh/gswt/gswt.zsh"
)

if [[ $1 != --write ]]; then
  print "add to $rc:"
  print -l -- $lines
  print ""
  print "run '$0 --write' to append the missing ones"
  exit 0
fi

for line in $lines; do
  if grep -qF -- "$line" $rc 2>/dev/null; then
    print "already present: $line"
  else
    print -- "$line" >> $rc
    print "appended: $line"
  fi
done

print ""
print "note: the fpath line only takes effect above compinit — move it if yours runs earlier"
