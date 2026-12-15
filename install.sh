#!/usr/bin/env bash
# Installs the "capsule dark" Omarchy bar widget (trujillo.capsule): copies the
# QML plugin into ~/.config/omarchy/plugins, enables it, puts it at the end of
# the bar's right section (replacing the four native status widgets it
# redraws), and installs the post-update hook that re-asserts all of it after
# every `omarchy update`.
#
# Usage: ./install.sh [--quiet] [--no-hook] [--no-restart]
# Safe to run any number of times.
set -euo pipefail

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/omarchy"
PLUGIN_ID="trujillo.capsule"
PLUGIN_SRC="$REPO_DIR/plugins/$PLUGIN_ID"
PLUGIN_DST="$CONFIG_DIR/plugins/$PLUGIN_ID"
HOOK_SRC="$REPO_DIR/hooks/post-update.d/50-capsule.sh"
HOOK_DST="$CONFIG_DIR/hooks/post-update.d/50-capsule.sh"
SHELL_JSON="$CONFIG_DIR/shell.json"

# Native widgets the capsule replaces in the bar.
NATIVE_IDS="omarchy.bluetooth omarchy.network omarchy.audio omarchy.power"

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
      sed -n '2,11p' "$0" | sed 's/^# \{0,1\}//'
      exit 0
      ;;
    *) echo "unknown option: $arg" >&2; exit 2 ;;
  esac
done

log() { (( QUIET )) || printf '%s\n' "$*"; }

# 1. Plugin files.
mkdir -p "$PLUGIN_DST"
install -m 0644 "$PLUGIN_SRC"/*.qml "$PLUGIN_SRC/manifest.json" "$PLUGIN_DST/"
log "plugin → $PLUGIN_DST"

# 2. Post-update hook.
if (( ! NO_HOOK )); then
  mkdir -p "$(dirname "$HOOK_DST")"
  install -m 0755 "$HOOK_SRC" "$HOOK_DST"
  log "hook → $HOOK_DST"
fi

# 3. Enable the plugin (idempotent).
if command -v omarchy >/dev/null 2>&1; then
  if ! omarchy plugin list 2>/dev/null | grep -q "^$PLUGIN_ID.*enabled"; then
    omarchy plugin enable "$PLUGIN_ID" >/dev/null 2>&1 || true
    log "plugin enabled"
  fi
fi

# 4. Bar layout: capsule rightmost in the right section, the four native
#    widgets it replaces removed. Only rewrites shell.json when it changes,
#    keeping one backup.
python3 - "$SHELL_JSON" "$PLUGIN_ID" $NATIVE_IDS <<'PY'
import json, os, shutil, sys

path, plugin_id = sys.argv[1], sys.argv[2]
drop = set(sys.argv[3:])
if not os.path.exists(path):
    sys.exit(0)
with open(path) as fh:
    data = json.load(fh)
layout = data.setdefault("bar", {}).setdefault("layout", {})
right = layout.setdefault("right", [])
before = json.dumps(data, sort_keys=True)
kept = [item for item in right if item.get("id") not in drop and item.get("id") != plugin_id]
layout["right"] = kept + [{"id": plugin_id}]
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
