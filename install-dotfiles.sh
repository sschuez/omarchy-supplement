#!/bin/bash

# Clone omarchy-dotfiles (if needed) and symlink its packages into ~ with Stow.
set -e

REPO_URL="https://github.com/sschuez/omarchy-dotfiles.git"
source "$(dirname "$(realpath "$0")")/setup-dir.sh"   # sets SETUP_DIR (~/Code/omarchy)
REPO_DIR="$SETUP_DIR/dotfiles"
PACKAGES=(bash hypr omarchy xcompose tmux nvim mise herdr bin claude rclone wifi clouds)   # add more as you create them

# Files we own outright instead of overlaying (relative to ~). Omarchy ships its
# own copy, and Stow won't replace a real file, so it's moved aside first.
OWNED_FILES=(
  .config/nvim/lazyvim.json   # LazyVim extras; edit with :LazyExtras
  .config/herdr/config.toml   # Herdr has no include mechanism
)

# Make sure Stow is installed (reuses install-stow.sh; does nothing if already there)
if ! command -v stow >/dev/null 2>&1; then
  bash "$(dirname "$0")/install-stow.sh"
fi

if [ -d "$REPO_DIR/.git" ]; then
  echo "omarchy-dotfiles already cloned, skipping clone"
else
  git clone "$REPO_URL" "$REPO_DIR"
fi

for file in "${OWNED_FILES[@]}"; do
  target="$HOME/$file"
  # -L: is a symlink (already ours). Only move real files out of the way.
  if [ -e "$target" ] && [ ! -L "$target" ]; then
    echo "Backing up Omarchy's $file"
    mv "$target" "$target.bak.$(date +%s)"
  fi
done

# Stow links a whole folder when it doesn't exist yet. These must be real
# folders with only the files inside linked: ~/.local/bin is shared with other
# tools, Omarchy's shell only loads plugins from real folders, and Herdr keeps
# its logs, sockets, session and plugin registry in ~/.config/herdr, which
# must not end up in the dotfiles repo. Nor must the links systemd makes in
# ~/.config/systemd/user when a unit is enabled.
REAL_DIRS=(
  .local/bin
  .config/omarchy/plugins/stephen.workspaces
  .claude/hooks
  .config/herdr
  .config/systemd/user
)
# My Trackpad plugin (speed sliders, four-finger gestures) only goes on a
# machine with a touchpad: a laptop's own, or a Magic Trackpad connected while
# this runs. The Hyprland overrides load its gestures only where it's linked.
has_touchpad() {
  udevadm info --export-db 2>/dev/null | grep -qx 'E: ID_INPUT_TOUCHPAD=1'
}
if has_touchpad; then
  PACKAGES+=(trackpad)
  REAL_DIRS+=(.config/omarchy/plugins/stephen.trackpad)
else
  echo "No touchpad; leaving out the trackpad package"
fi

for dir in "${REAL_DIRS[@]}"; do
  [ -L "$HOME/$dir" ] && rm "$HOME/$dir" # a folder link from an earlier run
  mkdir -p "$HOME/$dir"
done

# After the repos have moved, the links Stow made before point nowhere, and
# Stow refuses to replace a link it doesn't take for its own. So dead links at
# a path this repo provides are removed first, and Stow makes them afresh.
# systemd's links that start my units at login point into this repo too:
# dead ones are removed and remade by enabling the unit again after stowing.
for package in "${PACKAGES[@]}"; do
  while IFS= read -r -d '' path; do
    target="$HOME/${path#"$REPO_DIR/$package/"}"
    if [ -L "$target" ] && [ ! -e "$target" ]; then rm "$target"; fi
  done < <(find "$REPO_DIR/$package" -mindepth 1 -print0)
done
reenable=()
for link in "$HOME"/.config/systemd/user/*.wants/*; do
  [ -L "$link" ] && [ ! -e "$link" ] || continue
  unit=$(basename "$link")
  if compgen -G "$REPO_DIR/*/.config/systemd/user/$unit" >/dev/null; then
    rm "$link"
    reenable+=("$unit")
  fi
done

for package in "${PACKAGES[@]}"; do
  echo "Stowing $package"
  stow --restow --dir="$REPO_DIR" --target="$HOME" "$package"
done

# Restowing removes and remakes the links for a moment, and Hyprland reloads
# when its files change: if it caught that moment it skipped my overrides
# (keys, Caps Lock as Ctrl). Reload now that every link is back.
if [ -n "$HYPRLAND_INSTANCE_SIGNATURE" ]; then
  hyprctl reload >/dev/null
fi

if [ ${#reenable[@]} -gt 0 ]; then
  echo "Starting at login again: ${reenable[*]}"
  systemctl --user daemon-reload
  systemctl --user enable "${reenable[@]}"
fi
