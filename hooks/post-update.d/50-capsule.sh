#!/usr/bin/env bash
# Omarchy post-update hook: re-asserts the capsule plugin and the bar layout
# after an update. Installed by install.sh into
# ~/.config/omarchy/hooks/post-update.d/50-capsule.sh.
set -euo pipefail

REPO_DIR="${OMARCHY_CAPSULE_REPO:-$HOME/Projects/modificaciones_OMARCHY}"

if [[ -x "$REPO_DIR/install.sh" ]]; then
  "$REPO_DIR/install.sh" --hook
else
  echo "modificaciones_OMARCHY: install.sh not found at $REPO_DIR" >&2
  exit 1
fi
