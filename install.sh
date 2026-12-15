#!/usr/bin/env bash
# Installs the "capsule dark" bar customizations: the capsule plugin
# (trujillo.capsule) plus the restyled clones of the remaining right-side
# widgets (tray, keyboard layout, Gentle launcher, display), puts them in the
# bar's right section in capsule order, removes the widgets they replace (the
# native status four, the agents panel and the built-in tray/keyboard/display),
# and installs the post-update hook that re-asserts all of it after every
# `omarchy update`.
#
# Usage: ./install.sh [--quiet] [--no-hook] [--no-restart]
# Safe to run any number of times.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy"
PLUGINS_DST="$CONFIG_DIR/plugins"
HOOK_SRC="$REPO_DIR/hooks/post-update.d/50-capsule.sh"
HOOK_DST="$CONFIG_DIR/hooks/post-update.d/50-capsule.sh"
SHELL_JSON="$CONFIG_DIR/shell.json"

# Bar widgets, in the order they sit on the bar (rightmost last).
OUR_IDS="trujillo.tray trujillo.keyboard trujillo.gentle trujillo.monitor trujillo.capsule"
# Plugins that are not bar widgets but must be enabled the same way.
EXTRA_IDS="trujillo.osd"
# Widgets our skin replaces or the user dropped.
DROP_IDS="omarchy.bluetooth omarchy.network omarchy.audio omarchy.power omarchy.agents omarchy.tray omarchy.keyboard-layout omarchy.monitor"

QUIET=0
NO_HOOK=0
NO_RESTART=0
for arg in "$@"; do
  case "$arg" in
    --hook) QUIET=1 ;;          # run from the post-update hook
    --quiet) QUIET=1 ;;
    --no-hook) NO_HOOK=1 ;;
    --no-restart) NO_RESTART=1 ;;
    -h|--help)
      sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

log() { (( QUIET )) || printf '%s\n' "$*"; }

# 1. Plugin files: every directory under plugins/ goes to the user plugins dir.
for src in "$REPO_DIR"/plugins/*/; do
  id="$(basename "$src")"
  mkdir -p "$PLUGINS_DST/$id"
  cp -a "$src." "$PLUGINS_DST/$id/"
  log "plugin → $PLUGINS_DST/$id"
done

# 2. Post-update hook.
if (( ! NO_HOOK )); then
  mkdir -p "$(dirname "$HOOK_DST")"
  install -m 0755 "$HOOK_SRC" "$HOOK_DST"
  log "hook → $HOOK_DST"
fi

# 3. Enable our plugins and disable the agents widget the user dropped.
if command -v omarchy >/dev/null 2>&1; then
  list="$(omarchy plugin list 2>/dev/null || true)"
  for id in $OUR_IDS $EXTRA_IDS; do
    if ! grep -q "^$id.*enabled" <<<"$list"; then
      omarchy plugin enable "$id" >/dev/null 2>&1 || true
      log "plugin enabled: $id"
    fi
  done
  if grep -q "^omarchy.agents.*enabled" <<<"$list"; then
    omarchy plugin disable omarchy.agents >/dev/null 2>&1 || true
    log "plugin disabled: omarchy.agents"
  fi
fi

# 4. Bar layout: our widgets rightmost in `right`, in capsule order; the
#    widgets they replace removed. Only rewrites shell.json when it changes,
#    keeping one backup.
python3 - "$SHELL_JSON" "$OUR_IDS" "$DROP_IDS" <<'PY'
import json, os, shutil, sys

path = sys.argv[1]
our_ids = sys.argv[2].split()
drop = set(sys.argv[3].split())
if not os.path.exists(path):
    sys.exit(0)
with open(path) as fh:
    data = json.load(fh)
layout = data.setdefault("bar", {}).setdefault("layout", {})
right = layout.setdefault("right", [])
before = json.dumps(data, sort_keys=True)
kept = [item for item in right if item.get("id") not in drop and item.get("id") not in our_ids]
layout["right"] = kept + [{"id": plugin_id} for plugin_id in our_ids]
if json.dumps(data, sort_keys=True) == before:
    sys.exit(0)
shutil.copy2(path, path + ".capsule.bak")
with open(path, "w") as fh:
    json.dump(data, fh, indent=2, ensure_ascii=False)
    fh.write("\n")
print("bar layout updated")
PY

# 5. Restart the shell so the changed QML actually loads (Quickshell caches
#    component modules until the shell restarts). Skipped when no shell runs.
if (( ! NO_RESTART )) && command -v omarchy >/dev/null 2>&1; then
  if pgrep -f "quickshell -n -p .*/shell" >/dev/null 2>&1; then
    omarchy restart shell >/dev/null 2>&1 || true
    log "shell restarted"
  fi
fi

log "capsule installed"
