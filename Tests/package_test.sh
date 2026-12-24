#!/bin/bash
# Checks the built app: the Claude helper on both kinds of Mac, and what's inside the disk image.
cd "$(dirname "$0")/.." || exit 1
T=$(mktemp -d); trap 'hdiutil detach -quiet "$T/disk" 2>/dev/null; rm -rf "$T"' EXIT
n=0; fail=0; check() { n=$((n+1)); [ "$1" = "$2" ] || { echo "FAIL: $3 (wanted '$2', got '$1')"; fail=$((fail+1)); }; }
helper="build/ClaudeisMetaba2.app/Contents/Helpers/claude-hook"
export CLAUDEISMETABA2_SESSIONS="$T/sessions"
kinds=arm64; arch -x86_64 /usr/bin/true 2>/dev/null && kinds="arm64 x86_64" || echo "note: this Mac can't run the Intel version, so it wasn't tried"
for cpu in $kinds; do
  send() { out=$(printf '%s' "$1" | arch -$cpu "$helper" 4242 2>&1); check "$out/$?" "/0" "$cpu silent and successful"; }
  send '{"session_id":"s1","hook_event_name":"PreToolUse"}'; check "$(cut -d' ' -f1,2 "$T/sessions/s1")" "working 4242" "$cpu records work"
  send '{"session_id":"s1","hook_event_name":"Stop"}'; check "$(cut -d' ' -f1,2 "$T/sessions/s1")" "idle 4242" "$cpu records stopping"
  send 'not json'; send '{"session_id":"s1","hook_event_name":"SessionEnd"}'; check "$(ls -A "$T/sessions" | wc -l | tr -d ' ')" "0" "$cpu cleans up"
done
# The app must never see a half-written record: watch the folder while the helper writes 200 times.
(for i in $(seq 200); do echo '{"session_id":"s1","hook_event_name":"PreToolUse"}' | "$helper" 1; done) & writer=$!
extra=0; while kill -0 $writer 2>/dev/null; do for f in "$T/sessions/"*; do case "${f##*/}" in s1|'*') ;; *) extra=$((extra+1)) ;; esac; done; done; wait $writer
check "$extra" "0" "no stray files while writing"
check "$(find "$T" -name '.*' -type f | wc -l | tr -d ' ')" "0" "no leftovers after writing"
hdiutil attach -quiet -nobrowse -readonly -mountpoint "$T/disk" build/ClaudeisMetaba2.dmg
check "$(ls "$T/disk" | tr '\n' ',')" "Applications,ClaudeisMetaba2.app,Read me first.txt," "disk image contents"
check "$(readlink "$T/disk/Applications")" "/Applications" "Applications shortcut"
codesign --verify --deep --strict "$T/disk/ClaudeisMetaba2.app"; check "$?" "0" "app is intact"
check "$(lipo -archs "$T/disk/ClaudeisMetaba2.app/Contents/MacOS/ClaudeisMetaba2")" "x86_64 arm64" "runs on both kinds of Mac"
check "$(grep -rlaF -e /Users/ -e "$(git config --global user.email || echo /Users/)" "$T/disk/ClaudeisMetaba2.app" | wc -l | tr -d ' ')" "0" "nothing personal inside the app"
echo "$((n-fail)) of $n package checks passed"; [ $fail = 0 ]
