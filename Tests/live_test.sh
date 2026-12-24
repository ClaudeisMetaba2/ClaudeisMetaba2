#!/bin/bash
# Checks the installed app on this Mac, with the lid open, while a Claude session is working. Ends in the mode it started in.
id=$(sed -n 's/.*static let id = "\(.*\)".*/\1/p' "$(dirname "$0")/../Sources/Shared/AppInfo.swift")
job="gui/$UID/$id"; fail=0
start=$(defaults read "$id" mode 2>/dev/null || echo off)
switch() { ioreg -r -d1 -c IOPMrootDomain | grep -q '"SleepDisabled" = Yes' && echo on || echo off; }
pid() { launchctl print "$job" | awk '$1=="pid"{print $3; exit}'; }
expect() { for _ in $(seq 40); do [ "$(switch)" = "$1" ] && { echo "ok: $2"; return; }; sleep 0.5; done; echo "FAIL: $2 (switch is $(switch))"; fail=1; }
mode() { defaults write "$id" mode "$1"; launchctl kickstart -k "$job"; }
mode claude; expect on "While Claude works: stays awake"
old=$(pid); defaults write "$id" mode off; kill -9 "$old"
expect off "crash while awake: normal sleep comes back"
[ -n "$(pid)" ] && [ "$(pid)" != "$old" ] && echo "ok: restarted after the crash" || { echo "FAIL: not restarted"; fail=1; }
mode claude; expect on "stays awake again"
kill -TERM "$(pid)"; expect off "quit: normal sleep comes back"
sleep 12; [ -z "$(pid)" ] && echo "ok: stays closed after quitting" || { echo "FAIL: came back after quitting"; fail=1; }
open -a ClaudeisMetaba2; expect on "opening it from Applications starts it again"
mode "$start"; [ "$start" = off ] && expect off "back to Off"
exit $fail
