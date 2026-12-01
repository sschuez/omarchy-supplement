# Sourced by the install scripts, not run: sets SETUP_DIR, the folder holding
# this repo and its neighbours (~/Code/omarchy: supplement, dotfiles, themes,
# brainfm-tui, window-overview). Taken from where this file really is, so it
# works from any folder and through links.
#
# This repo must be in a folder named supplement. Anything else is the old
# layout (~/Code/omarchy-supplement and friends), where the scripts would
# clone fresh copies next to it: stop and say how to move.

SUPPLEMENT_DIR="$(dirname "$(realpath "${BASH_SOURCE[0]}")")"
SETUP_DIR="$(dirname "$SUPPLEMENT_DIR")"

if [ "$(basename "$SUPPLEMENT_DIR")" != supplement ]; then
  cat >&2 <<EOF
This repo is at $SUPPLEMENT_DIR, but the scripts expect it in a folder named
supplement, next to dotfiles, themes and brainfm-tui. Move them, e.g.:

  mkdir -p ~/Code/omarchy
  mv ~/Code/omarchy-supplement ~/Code/omarchy/supplement
  mv ~/Code/omarchy-dotfiles   ~/Code/omarchy/dotfiles
  mv ~/Code/omarchy-themes     ~/Code/omarchy/themes
  mv ~/Code/brainfm-tui        ~/Code/omarchy/brainfm-tui

then run ~/Code/omarchy/supplement/install-all.sh, which remakes every link.
EOF
  exit 1
fi
