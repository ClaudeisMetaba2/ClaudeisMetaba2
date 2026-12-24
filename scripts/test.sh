#!/bin/bash
# Runs every test in temporary folders. Doesn't touch this Mac's sleep settings or Claude's settings.
cd "$(dirname "$0")/.." && mkdir -p build || exit 1
swiftc -swift-version 5 -target "$(uname -m)-apple-macos13.0" -o build/tests \
  Sources/Shared/*.swift Sources/App/{Controller,OrderedJSON,ClaudeLink,ClaudeSettings,Setup,MacPower,MenuText}.swift Tests/main.swift && build/tests
