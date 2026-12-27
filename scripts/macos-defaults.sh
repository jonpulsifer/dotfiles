#!/bin/sh
set -eu

if [ "$(uname -s)" != Darwin ]; then
  echo "macos:defaults requires macOS" >&2
  exit 1
fi

defaults write -g com.apple.swipescrolldirection -bool false

# Fastest repeat and shortest delay in System Settings.
defaults write -g KeyRepeat -int 2
defaults write -g InitialKeyRepeat -int 15

defaults -currentHost write com.apple.Spotlight MenuItemHidden -bool true
# Control Center uses 18 for "Always Show in Menu Bar".
defaults -currentHost write com.apple.controlcenter Battery -int 18
defaults -currentHost write com.apple.controlcenter BatteryShowPercentage -bool true
defaults -currentHost write com.apple.controlcenter Sound -int 18

defaults write com.apple.dock persistent-apps -array
defaults write com.apple.dock persistent-others -array
defaults write com.apple.dock show-recents -bool false

for process in Dock ControlCenter; do
  if pgrep -x -u "$(id -u)" "$process" >/dev/null; then
    killall -u "$(id -un)" "$process"
  fi
done

echo "Log out and back in for all settings to take effect."
