#!/bin/bash
# Remakes the guide's pictures. Windows appear on screen for a few seconds.
# With --clean <picture>, only removes hidden details from that picture.
cd "$(dirname "$0")/.." && mkdir -p build images || exit 1
swiftc -swift-version 5 -o build/make_pictures Sources/Shared/{AppInfo,Policy}.swift Sources/App/{ClaudeLink,WelcomeView,MenuText}.swift scripts/pictures/main.swift \
  || exit 1
[ "$1" = --clean ] && exec build/make_pictures --clean "$2"
build/make_pictures images && cp build/AppIcon.iconset/icon_128x128@2x.png images/icon.png
