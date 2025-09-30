#!/usr/bin/env bash
# Stage 45: Apply wallpaper (after Dock), robust across Spaces/DB
set -euo pipefail

. "$(cd "$(dirname "$0")" && pwd)/_lib.sh" 2>/dev/null || true
if ! command -v step >/dev/null 2>&1; then step(){ printf "\n==> %s\n" "$*"; }; fi
if ! command -v info >/dev/null 2>&1; then info(){ printf "%s\n" "$*"; }; fi
if ! command -v ok   >/dev/null 2>&1; then ok(){ printf "✓ %s\n" "$*"; }; fi
if ! command -v warn >/dev/null 2>&1; then warn(){ printf "⚠ %s\n" "$*"; }; fi
if ! command -v run  >/dev/null 2>&1; then run(){ printf "+ %s\n" "$*"; "$@"; }; fi

# Args: optional --flash for a brief solid color to confirm change
FLASH=0
for arg in "$@"; do
  case "$arg" in
    --flash) FLASH=1 ;;
  esac
done

MECH=""
REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
WALL_SRC="$REPO_DIR/assets/wallpapers/default.jpg"
WALL_DST="$HOME/Pictures/Wallpapers/default.jpg"

if [[ ! -f "$WALL_SRC" ]]; then
  warn "Wallpaper not found at $WALL_SRC (skipping)"
  exit 0
fi

step "Applying wallpaper (1/3)"
run mkdir -p "$(dirname "$WALL_DST")"
run cp -f "$WALL_SRC" "$WALL_DST"
info "Target wallpaper: $WALL_DST"

# Optional: flash a bright solid color first so the change is obvious
if [[ $FLASH -eq 1 ]]; then
  for f in "Electric Blue.png" "Yellow.png" "Cyan.png" "Black.png"; do
    if [[ -f "/System/Library/Desktop Pictures/Solid Colors/$f" ]]; then
      osascript -e 'tell application "Finder" to set desktop picture to POSIX file "'"/System/Library/Desktop Pictures/Solid Colors/$f"'"' || true
      run killall Dock || true
      sleep 2
      break
    fi
  done
fi

# Prefer Dock DB updates across all DBs (avoids Automation prompts)
UPDATED_DB=0
if command -v sqlite3 >/dev/null 2>&1; then
  DOCK_DIR="$HOME/Library/Application Support/Dock"
  if [[ -d "$DOCK_DIR" ]]; then
    ESCAPED_DST=$(printf "%s" "$WALL_DST" | sed "s/'/''/g")
    shopt -s nullglob
    DBS=("$DOCK_DIR"/*desktoppicture*.db)
    shopt -u nullglob
    if (( ${#DBS[@]} > 0 )); then
      for DB in "${DBS[@]}"; do
        info "Setting wallpaper in Dock DB: $DB"
        run sqlite3 "$DB" "update data set value = '$ESCAPED_DST'" || true
      done
      UPDATED_DB=1
      MECH="DockDB"
    fi
  fi
fi

if [[ "$UPDATED_DB" -ne 1 ]]; then
  info "Dock DB not available; using Finder AppleScript (may prompt)"
  if osascript -e 'tell application "Finder" to set desktop picture to POSIX file "'"$WALL_DST"'"'; then
    MECH="Finder"
  else
    warn "AppleScript failed; open System Settings → Privacy & Security → Automation to grant permission."
    run open "x-apple.systempreferences:com.apple.preference.security?Privacy_Automation" || true
  fi
fi

step "Finalizing wallpaper via preferences (2/3)"
TMP_PLIST="$(mktemp -t com.apple.desktop.XXXXXX.plist)"
if ! defaults -currentHost export com.apple.desktop "$TMP_PLIST" 2>/dev/null; then
  cat >"$TMP_PLIST" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict/>
</plist>
PLIST
fi
/usr/libexec/PlistBuddy -c "Add :Background dict" "$TMP_PLIST" 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Add :Background:default dict" "$TMP_PLIST" 2>/dev/null || true
/usr/libexec/PlistBuddy -c "Set :Background:default:ImageFilePath '$WALL_DST'" "$TMP_PLIST" 2>/dev/null || \
  /usr/libexec/PlistBuddy -c "Add :Background:default:ImageFilePath string '$WALL_DST'" "$TMP_PLIST"
/usr/libexec/PlistBuddy -c "Set :Background:default:Change Never" "$TMP_PLIST" 2>/dev/null || \
  /usr/libexec/PlistBuddy -c "Add :Background:default:Change string Never" "$TMP_PLIST"
run defaults -currentHost import com.apple.desktop "$TMP_PLIST"
run rm -f "$TMP_PLIST"
run killall cfprefsd || true
info "Wallpaper preference written for current host"

step "Refreshing UI (3/3)"
run killall Dock || true
run killall Finder || true
run killall SystemUIServer || true

CUR_FINAL=$(osascript -e 'try tell application "System Events" to return POSIX path of ((picture of item 1 of desktops) as alias) on error return "" end try' 2>/dev/null || true)
[ -n "$CUR_FINAL" ] && info "Final wallpaper (Desktop 1): $CUR_FINAL"
[ -n "${MECH:-}" ] && info "Wallpaper mechanism: $MECH"

ok "Wallpaper applied"

