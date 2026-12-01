#!/bin/bash

# My Omarchy themes and their wallpapers, from their own repo (omarchy-themes,
# kept out of omarchy-dotfiles because the wallpapers are large). Each theme
# folder is linked into ~/.config/omarchy/themes, so the theme switcher lists
# it and edits land in the repo.
#
# Milky Matcha is someone else's theme with no licence to copy it, so it isn't
# in my repo: it's cloned from its own, and my two files with its exact colours
# are laid over it. Its .git folder is removed, because Omarchy drops the
# Neovim scheme (neovim.lua) of a theme installed from git.
#
# A copy already there is left as it is (pull it yourself to update). Doesn't
# switch themes.
set -e

REPO_URL="https://github.com/sschuez/omarchy-themes.git"
SETUP_DIR="$(cd "$(dirname "$0")/.." && pwd)"   # the folder holding this repo and its neighbours (~/Code/omarchy)
REPO_DIR="$SETUP_DIR/themes"
THEMES_DIR="$HOME/.config/omarchy/themes"
THEMES=(hearth gruvbox-light-soft everforest-light-soft kanagawa-lotus solarized-light jellybeans)   # add more as you create them

MATCHA_URL="https://github.com/hipsterusername/omarchy-milkmatcha-light-theme.git"
MATCHA_DIR="$THEMES_DIR/milky-matcha"

if [ -d "$REPO_DIR/.git" ]; then
  echo "omarchy-themes already cloned, skipping clone"
else
  git clone "$REPO_URL" "$REPO_DIR"
fi

mkdir -p "$THEMES_DIR"
for theme in "${THEMES[@]}"; do
  target="$THEMES_DIR/$theme"
  # A real folder of the same name (made by hand before) is moved aside, out of
  # the themes folder so the switcher doesn't list it twice.
  if [ -e "$target" ] && [ ! -L "$target" ]; then
    backup="$HOME/.config/omarchy/themes-backup/$theme.$(date +%s)"
    echo "Moving the existing $theme theme to $backup"
    mkdir -p "$(dirname "$backup")"
    mv "$target" "$backup"
  fi
  ln -sfn "$REPO_DIR/$theme" "$target"
done

if [ -d "$MATCHA_DIR" ]; then
  echo "Milky Matcha already installed, skipping clone"
else
  echo "Installing Milky Matcha"
  tmp=$(mktemp -d)
  git clone --depth 1 "$MATCHA_URL" "$tmp/milky-matcha"
  rm -rf "${tmp:?}/milky-matcha/.git"
  mv "$tmp/milky-matcha" "$MATCHA_DIR"
  rmdir "$tmp"
fi
cp "$REPO_DIR/milky-matcha/colors.toml" "$REPO_DIR/milky-matcha/foot.ini" "$MATCHA_DIR/"
