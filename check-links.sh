#!/bin/bash

# Lists links in ~ that point nowhere: after a repo moved or a file was renamed
# in omarchy-dotfiles or omarchy-themes, the links into it break. The fix is
# always to run install-all.sh (or the one install script) again, which makes
# every link afresh from where the repos are now.
#
# Looks where these repos link to: ~ itself, ~/.config, ~/.local/bin and
# ~/.claude/hooks. Browsers' lock files (Singleton*) are links that point
# nowhere on purpose and are skipped. Changes nothing; exits 1 if it found any.

broken=()
while IFS= read -r -d '' link; do
  broken+=("$link -> $(readlink "$link")")
done < <(
  {
    find "$HOME" -maxdepth 1 -xtype l -print0
    find "$HOME/.config" -maxdepth 5 -xtype l ! -name 'Singleton*' -print0
    find "$HOME/.local/bin" "$HOME/.claude/hooks" -maxdepth 1 -xtype l -print0
  } 2>/dev/null
)

if [ ${#broken[@]} -eq 0 ]; then
  echo "All links in ~ point somewhere"
  exit 0
fi

echo "Links that point nowhere (run install-all.sh again to remake them):" >&2
printf '  %s\n' "${broken[@]}" >&2
exit 1
