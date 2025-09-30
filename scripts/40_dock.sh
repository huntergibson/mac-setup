#!/usr/bin/env bash
# Stage 40: Dock layout and behavior (with clear progress + safe quoting)
set -euo pipefail
. "$(cd "$(dirname "$0")" && pwd)/_lib.sh"

step "Customizing Dock (1/3): visibility & size"
# Always show Dock (no autohide) and set icon size
run defaults write com.apple.dock autohide -bool false
run defaults write com.apple.dock tilesize -int 36

# Need dockutil (installed in Stage 20)
require dockutil
DOCKUTIL_BIN="$(command -v dockutil || true)"

# Helper: add app safely without breaking on spaces; also show progress
add_app() {
  local app="$1" idx="$2" total="$3"
  local name
  name="$(basename "$app" .app)"
  if [[ -e "$app" ]]; then
    printf "[${idx}/${total}] add %s\n" "$name"
    printf "+ dockutil --add '%s' --no-restart\n" "$app"
    if "$DOCKUTIL_BIN" --add "$app" --no-restart; then
      ok "Added $name"
    else
      warn "Failed adding $name"
    fi
  else
    warn "[${idx}/${total}] Skipping $name — not installed yet. Re-run scripts/40_dock.sh after apps install."
  fi
}

step "Rebuilding Dock (2/3)"
# Start from a clean slate
run "$DOCKUTIL_BIN" --remove all --no-restart

APPS=(
  "/Applications/Google Chrome.app"
  "/Applications/Notion.app"
  "/Applications/Visual Studio Code.app"
  "/Applications/Microsoft Excel.app"
)

TOTAL=${#APPS[@]}
COUNT=0
for app in "${APPS[@]}"; do
  COUNT=$((COUNT+1))
  add_app "$app" "$COUNT" "$TOTAL"
done

step "Applying changes (3/3)"
run killall Dock || true
ok "Dock updated"
