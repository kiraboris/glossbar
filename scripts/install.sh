#!/bin/bash
# Installs GlossBar to ~/Applications and starts it at login.
set -euo pipefail
cd "$(dirname "$0")"
APP="$HOME/Applications/GlossBar.app"
[ -d GlossBar.app ] || { echo "GlossBar.app not found next to install.sh"; exit 1; }
LABEL="$(defaults read "$(pwd)/GlossBar.app/Contents/Info" CFBundleIdentifier)"
PLIST="$HOME/Library/LaunchAgents/$LABEL.plist"

# Stop a running copy
launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null || true
pkill -x GlossBar 2>/dev/null || true
for _ in 1 2 3 4 5 6 7 8 9 10; do pgrep -x GlossBar >/dev/null || break; sleep 0.5; done

mkdir -p "$HOME/Applications" "$HOME/Library/LaunchAgents"
rm -rf "$APP"
ditto GlossBar.app "$APP"
xattr -dr com.apple.quarantine "$APP" 2>/dev/null || true

# Plain launch at login. Restarts after a crash, but "Quit GlossBar" stays quit until next login.
cat > "$PLIST" <<PL
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
 <key>Label</key><string>$LABEL</string>
 <key>ProgramArguments</key><array><string>$APP/Contents/MacOS/GlossBar</string></array>
 <key>RunAtLoad</key><true/>
 <key>KeepAlive</key><dict><key>SuccessfulExit</key><false/></dict>
 <key>LimitLoadToSessionType</key><string>Aqua</string>
</dict></plist>
PL
launchctl bootstrap "gui/$(id -u)" "$PLIST"
echo "GlossBar $(defaults read "$APP/Contents/Info" CFBundleShortVersionString) installed and running."
echo "Now switch on GlossBar under System Settings > Privacy & Security > Accessibility."
