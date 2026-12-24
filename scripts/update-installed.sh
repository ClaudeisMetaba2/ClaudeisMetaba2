#!/bin/bash
# For development: puts the freshly built app in Applications and restarts it. Setup must have been done once.
set -euo pipefail
cd "$(dirname "$0")/.."
id=$(sed -n 's/.*static let id = "\(.*\)".*/\1/p' Sources/Shared/AppInfo.swift)
launchctl bootout "gui/$UID/$id" 2>/dev/null || true
for _ in $(seq 20); do pgrep -qx ClaudeisMetaba2 || break; sleep 0.2; done
rm -rf /Applications/ClaudeisMetaba2.app
ditto build/ClaudeisMetaba2.app /Applications/ClaudeisMetaba2.app
launchctl bootstrap "gui/$UID" "$HOME/Library/LaunchAgents/$id.plist"
