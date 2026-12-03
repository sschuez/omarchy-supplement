#!/bin/bash

# Hook omarchy-dotfiles into Omarchy and Claude Code, without owning their files:
# - one include line per Omarchy config file (bash, Hyprland, XCompose, tmux),
#   added only if it isn't there yet
# - the cloned workspaces widget switched on in Omarchy's bar, my Window
#   Overview plugin installed from its own repo, the AirPods plugin with
#   its daemon, and my Trackpad plugin where there's a touchpad
# - my Herdr plugins (Ctrl+h/j/k/l navigation, tab names) registered with Herdr
# - Claude Code hooks merged into ~/.claude/settings.json, and its fullscreen
#   renderer switched off, and my mods (claude-mods in omarchy-dotfiles)
#   installed
# Safe to re-run.
set -e

source "$(dirname "$(realpath "$0")")/setup-dir.sh"   # sets SETUP_DIR (~/Code/omarchy)

add_line() {
  local file="$1"
  local line="$2"
  local comment="${3:-#}"   # comment marker for this file type; defaults to #

  if [ ! -f "$file" ]; then
    echo "Missing $file. Is Omarchy installed?" >&2
    exit 1
  fi

  if grep -qxF "$line" "$file"; then
    echo "Already set up: $file"
  else
    printf '\n%s Personal overrides from omarchy-dotfiles\n%s\n' "$comment" "$line" >> "$file"
    echo "Added overrides to $file"
  fi
}

# Bash: load personal aliases after Omarchy's
add_line "$HOME/.bashrc" '[[ -r ~/.config/bash/aliases ]] && source ~/.config/bash/aliases'

# Hyprland: load personal overrides last (Lua comments use --)
HYPR_LINE='if io.open(os.getenv("HOME") .. "/.config/hypr/overrides.lua") then require("hypr.overrides") end'
add_line "$HOME/.config/hypr/hyprland.lua" "$HYPR_LINE" '--'

# Apply the Hyprland changes right away (does nothing if Hyprland isn't running)
hyprctl reload >/dev/null 2>&1 || true

# XCompose: Windows-style dead keys (I'm, not Iḿ), loaded after Omarchy's rules
add_line "$HOME/.XCompose" 'include "%H/.config/xcompose/dead-keys"'
omarchy restart xcompose >/dev/null 2>&1 || true

# tmux: load personal overrides at the end of Omarchy's tmux.conf
add_line "$HOME/.config/tmux/tmux.conf" 'source-file -q ~/.config/tmux/overrides.conf'
tmux source-file ~/.config/tmux/tmux.conf >/dev/null 2>&1 || true

# Omarchy bar: use my copy of the workspaces widget (shows all ten workspaces).
# It replaces the built-in omarchy.workspaces; needs the shell running.
omarchy-shell shell rescanPlugins >/dev/null 2>&1 || true
omarchy plugin enable stephen.workspaces >/dev/null 2>&1 || true

PLUGINS_DIR="$HOME/.config/omarchy/plugins"

# My Trackpad plugin (speed sliders, four-finger gestures), where
# install-dotfiles.sh linked it: only on a machine with a touchpad.
if [ -e "$PLUGINS_DIR/stephen.trackpad/manifest.json" ]; then
  omarchy plugin enable stephen.trackpad >/dev/null 2>&1 || true
fi

# Install a shell plugin from its repo and switch it on. A copy that is already
# there is left alone and only switched on. When it can't be installed
# (offline, shell not running) it says so and the script goes on: run it again.
add_plugin() {
  local id="$1" url="$2"
  if [ -e "$PLUGINS_DIR/$id" ]; then
    omarchy plugin enable "$id" >/dev/null 2>&1 || true
    echo "Already set up: $id"
  elif ! omarchy plugin add "$url" --enable --yes; then
    echo "Could not install $id; run this script again" >&2
  fi
}

# Window Overview and its Alt+Tab switcher (keys are in the Hyprland overrides):
# my own plugin, fetched from its own repo. A copy that is already there,
# installed or linked for development, is left alone and only switched on.
# A failure here (offline, shell not running) doesn't stop the rest of this
# script; run it again later.
WINDOW_OVERVIEW="io.github.sschuez.window-overview"
WINDOW_OVERVIEW_DIR="$PLUGINS_DIR/$WINDOW_OVERVIEW"
# A link to my working copy that points nowhere (the repos have moved): link
# the copy next to this repo instead, or with none, remove it and install.
if [ -L "$WINDOW_OVERVIEW_DIR" ] && [ ! -e "$WINDOW_OVERVIEW_DIR" ]; then
  if [ -d "$SETUP_DIR/window-overview" ]; then
    ln -sfn "$SETUP_DIR/window-overview" "$WINDOW_OVERVIEW_DIR"
  else
    rm "$WINDOW_OVERVIEW_DIR"
  fi
fi
add_plugin "$WINDOW_OVERVIEW" https://github.com/sschuez/omarchy-window-overview

# AirPods in the bar (battery per pod and case, listening modes):
# thisisgm/omarchy-pods from the plugin marketplace. The plugin only draws the
# panel; its `setup` installs build packages (asks for sudo), builds the
# librepods daemon into ~/.local and enables librepods.service. setup runs only
# while the daemon is missing; update with `omarchy plugin update`, then run
# setup again by hand. Failures here don't stop the rest of this script.
AIRPODS="io.github.thisisgm.omapods"
AIRPODS_DIR="$PLUGINS_DIR/$AIRPODS"
add_plugin "$AIRPODS" https://github.com/thisisgm/omarchy-pods
if [ -x "$AIRPODS_DIR/setup" ] && [ ! -x "$HOME/.local/bin/librepods" ]; then
  "$AIRPODS_DIR/setup" ||
    echo "Could not build the AirPods daemon; run $AIRPODS_DIR/setup" >&2
fi

# Herdr: my three plugins. Their files come with the herdr dotfiles package, but
# Herdr only runs a plugin once it's linked. Linking works without Herdr
# running and is safe to repeat (it also repairs a link to a folder that has
# moved). Failures here don't stop the rest of this script.
#   navigate-plugin  Ctrl+h/j/k/l across panes and Neovim splits, like tmux.
#                    The keys are in Herdr's config.toml; unlinked, they do
#                    nothing.
#   tabs-plugin      Tab names like tmux's automatic-rename: "2 nvim". Its
#                    shell hook is at the end of ~/.config/bash/aliases; open
#                    a new terminal for it.
#   lasttab-plugin   Closing a tab goes back to the tab you came from, as
#                    tmux's kill-window does, not to the tab next to it.
if ! command -v herdr >/dev/null 2>&1; then
  echo "Herdr isn't installed; skipping its plugins"
else
  # Tab names used to come from the community plugin herdr-automatic-rename:
  # 5,000 lines of shell that took about 100 ms a run, on every focus change.
  # Where it's still installed, remove it, hand its "[2] name" tabs over to
  # tabs-plugin (a bare number is a tab it may name) and clear what it left.
  HERDR_OLD_RENAME="herdr-automatic-rename"
  if herdr plugin list --json 2>/dev/null |
    jq -e --arg id "$HERDR_OLD_RENAME" '.result.plugins[]? | select(.plugin_id == $id)' >/dev/null 2>&1; then
    if herdr plugin uninstall "$HERDR_OLD_RENAME" >/dev/null 2>&1; then
      echo "Removed: Herdr plugin $HERDR_OLD_RENAME"
    else
      echo "Could not remove the Herdr plugin $HERDR_OLD_RENAME; run: herdr plugin uninstall $HERDR_OLD_RENAME" >&2
    fi
    herdr workspace list 2>/dev/null | jq -r '.result.workspaces[]?.workspace_id' 2>/dev/null |
      while IFS= read -r workspace; do
        herdr tab list --workspace "$workspace" 2>/dev/null |
          jq -r '.result.tabs[]? | select(.label | test("^\\[[0-9]+\\] ")) | .tab_id' 2>/dev/null
      done | while IFS= read -r tab; do
        herdr tab rename "$tab" 1 >/dev/null 2>&1 || true
      done
  fi
  # Its settings were a dotfiles link; Stow leaves the link behind once the
  # file is gone from the package.
  if [ -L "$HOME/.config/$HERDR_OLD_RENAME" ] && [ ! -e "$HOME/.config/$HERDR_OLD_RENAME" ]; then
    rm "$HOME/.config/$HERDR_OLD_RENAME"
  fi
  rm -rf "$HOME/.local/state/$HERDR_OLD_RENAME"

  for herdr_plugin in navigate tabs lasttab; do
    herdr_id="stephen.$herdr_plugin"
    herdr_dir="$HOME/.config/herdr/$herdr_plugin-plugin"
    if [ ! -f "$herdr_dir/herdr-plugin.toml" ]; then
      echo "Missing $herdr_dir; run install-dotfiles.sh, then this script again" >&2
    elif herdr_output=$(herdr plugin link "$herdr_dir" 2>&1) &&
      herdr_output=$(herdr plugin list 2>&1) &&
      grep -qF -- "- $herdr_id " <<<"$herdr_output"; then
      herdr plugin enable "$herdr_id" >/dev/null 2>&1 || true
      echo "Linked: Herdr plugin $herdr_id"
    else
      echo "Could not link the Herdr plugin $herdr_id; run this script again. Herdr said:" >&2
      echo "$herdr_output" >&2
    fi
  done

  # Name the tabs that are open now; later ones follow Herdr's events. Does
  # nothing when Herdr isn't running.
  "$HOME/.config/herdr/tabs-plugin/tabname" all >/dev/null 2>&1 || true
fi

# Claude Code hooks. Claude Code writes settings.json itself, so merge them in
# rather than own the file:
# - WorktreeCreate/WorktreeRemove go through `wt` (omarchy-dotfiles), so
#   `claude --worktree <name>` gets its own ports and databases, and full cleanup
# - PreToolUse safety hooks (~/.claude/hooks, claude package): no bare bin/ci on
#   protected branches, no destructive database commands. Other PreToolUse
#   hooks are kept.
# - No "tui": "fullscreen": it draws on the alternate screen, so Herdr/tmux copy
#   mode (prefix [) can't scroll back through a session. /tui or Claude Code's
#   fullscreen prompt can switch it back on; re-running this script undoes that.
CLAUDE_SETTINGS="$HOME/.claude/settings.json"
mkdir -p "$(dirname "$CLAUDE_SETTINGS")"
[ -f "$CLAUDE_SETTINGS" ] || echo '{}' >"$CLAUDE_SETTINGS"
tmp=$(mktemp)
jq 'del(.tui)
  | .hooks.WorktreeCreate = [{"hooks": [{"type": "command", "command": "$HOME/.local/bin/wt hook create"}]}]
  | .hooks.WorktreeRemove = [{"hooks": [{"type": "command", "command": "$HOME/.local/bin/wt hook remove"}]}]
  | .hooks.PreToolUse = ((.hooks.PreToolUse // [])
      | map(select([.hooks[]?.command] | any(test("/\\.claude/hooks/block-")) | not)))
    + [{"matcher": "Bash", "hooks": [
        {"type": "command", "command": "$HOME/.claude/hooks/block-bin-ci-on-protected.sh"},
        {"type": "command", "command": "$HOME/.claude/hooks/block-destructive-db.sh"}]}]' \
  "$CLAUDE_SETTINGS" >"$tmp"
if cmp -s "$tmp" "$CLAUDE_SETTINGS"; then
  echo "Already set up: $CLAUDE_SETTINGS"; rm "$tmp"
else
  cat "$tmp" >"$CLAUDE_SETTINGS"; rm "$tmp"; echo "Updated Claude Code settings in $CLAUDE_SETTINGS"
fi

# Claude Code mods: the folder claude-mods in omarchy-dotfiles is a plugin
# marketplace of its own (not a Stow package). Installed from that folder,
# Claude Code reads each mod in place, so an edit there takes effect with
# /reload-plugins. Installing again does nothing. Failures here (Claude Code
# not installed yet) don't stop the rest of this script.
#   context-bar  /context-bar: the context window as a stacked bar above the
#                prompt, a colour per category as /context draws them
if ! command -v claude >/dev/null 2>&1; then
  echo "Claude Code isn't installed; skipping its mods"
else
  # After the repos have moved, Claude Code still knows the marketplace at its
  # old path and refuses the new one ("already added from a different
  # source"): forget it and install again from here.
  claude_mods="$SETUP_DIR/dotfiles/claude-mods"
  install_claude_mod() {
    local output
    output=$(claude plugin install "$1" --marketplace "$claude_mods" 2>&1) && return 0
    if grep -q "different source" <<<"$output"; then
      claude plugin marketplace remove omarchy-dotfiles >/dev/null 2>&1 || true
      output=$(claude plugin install "$1" --marketplace "$claude_mods" 2>&1) && return 0
    fi
    echo "$output" >&2
    return 1
  }
  for claude_mod in context-bar; do
    if install_claude_mod "$claude_mod"; then
      echo "Installed: Claude Code mod $claude_mod"
    else
      echo "Could not install the Claude Code mod $claude_mod; run this script again" >&2
    fi
  done
fi
