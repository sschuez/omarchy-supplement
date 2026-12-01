#!/bin/bash

# Lists links in ~ into these repos that point nowhere, as after a repo moved
# or a file in omarchy-dotfiles or omarchy-themes was renamed. The fix is
# always to run install-all.sh again, which makes every link afresh from where
# the repos are now.
#
# Looks where these repos link to: ~ itself, ~/.config (systemd's links
# included), ~/.local/bin and ~/.claude/hooks, and reports only links whose
# target names omarchy, so other programs' leftovers stay out of it. Browsers'
# lock files (Singleton*, pointing at "<hostname>-<pid>") are skipped. Changes
# nothing; exits 1 if it found any.
set -e

broken=()
while IFS= read -r -d '' link; do
  target=$(readlink "$link")
  [[ $target == *omarchy* ]] && broken+=("$link -> $target")
done < <(
  {
    find "$HOME" -maxdepth 1 -xtype l -print0
    find "$HOME/.config" -maxdepth 5 -xtype l ! -name 'Singleton*' -print0
    find "$HOME/.local/bin" "$HOME/.claude/hooks" -maxdepth 1 -xtype l -print0
  } 2>/dev/null || true
)

if [ ${#broken[@]} -eq 0 ]; then
  echo "All links into these repos point somewhere"
  exit 0
fi

echo "Links into these repos that point nowhere (run install-all.sh again to remake them):" >&2
printf '  %s\n' "${broken[@]}" >&2
exit 1
