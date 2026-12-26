#!/bin/bash
# Removes GlossBar, its launch agent and its settings. The log stays in ~/Library/Logs/GlossBar.log.
APP="$HOME/Applications/GlossBar.app"
LABEL="$(defaults read "$APP/Contents/Info" CFBundleIdentifier 2>/dev/null)"
if [ -n "$LABEL" ]; then
  launchctl bootout "gui/$(id -u)/$LABEL" 2>/dev/null
  rm -f "$HOME/Library/LaunchAgents/$LABEL.plist"
  defaults delete "$LABEL" 2>/dev/null
fi
pkill -x GlossBar 2>/dev/null
rm -rf "$APP"
echo "GlossBar removed. You can also delete its entry under System Settings > Privacy & Security > Accessibility."
