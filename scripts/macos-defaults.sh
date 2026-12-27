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

defaults write com.apple.dock persistent-apps -array
defaults write com.apple.dock persistent-others -array
defaults write com.apple.dock show-recents -bool false
if pgrep -x -u "$(id -u)" Dock >/dev/null; then
  killall -u "$(id -un)" Dock
fi

echo "Log out and back in for all input settings to take effect."
