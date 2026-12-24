#!/bin/bash
# The full lid test. Waits for the lid to close, checks the Mac stays awake and online for a minute,
# then ends the hold as if Claude had finished.
# The app is killed and restarted in Off, so it takes the same steps: switch off, lid is closed, sleep now.
# Puts the original mode back once the lid is open. Usage: lid_sleep_test.sh <log file>
id=$(sed -n 's/.*static let id = "\(.*\)".*/\1/p' "$(dirname "$0")/../Sources/Shared/AppInfo.swift")
out="$1"; : > "$out"; job="gui/$UID/$id"; start=$(date +%s)
mode=$(defaults read "$id" mode 2>/dev/null || echo off)
note() { echo "$(date '+%s %H:%M:%S') $*" >> "$out"; }
lid() { ioreg -r -d1 -c IOPMrootDomain | grep -q '"AppleClamshellState" = Yes' && echo closed || echo open; }
switch() { ioreg -r -d1 -c IOPMrootDomain | grep -q '"SleepDisabled" = Yes' && echo on || echo off; }
note "armed, mode $mode, switch $(switch)"
until [ "$(lid)" = closed ]; do
  (( $(date +%s) - start > 1800 )) && { note "END lid never closed, nothing changed"; exit 1; }
  sleep 1
done
note "lid closed, switch $(switch)"
for _ in $(seq 20); do
  [ "$(lid)" = open ] && break
  note "holding, switch $(switch), online $(curl -s -m 2 -o /dev/null -w '%{http_code}' http://captive.apple.com/hotspot-detect.html)"; sleep 3
done
[ "$(lid)" = open ] && { note "END opened too early, nothing changed"; exit 1; }
trap 'defaults write "$id" mode "$mode"; launchctl kickstart -k "$job"' EXIT
defaults write "$id" mode off
kill -9 "$(launchctl print "$job" | awk '$1=="pid"{print $3; exit}')"
note "trigger sent"
while [ "$(lid)" = closed ]; do note "running, switch $(switch)"; sleep 2; done
note "END lid open"
