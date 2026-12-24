#!/bin/bash
# Shows how the installed app is doing on this Mac. Changes nothing.
id=$(sed -n 's/.*static let id = "\(.*\)".*/\1/p' "$(dirname "$0")/../Sources/Shared/AppInfo.swift")
support="$HOME/Library/Application Support/ClaudeisMetaba2"
echo "permission:  $(sudo -k -n -l 2>/dev/null | grep -F disablesleep | sed 's/^ *//' || true)"
echo "other commands: $(sudo -k -n /usr/bin/pmset -g live 2>&1 | head -1)"
echo "app:         $(launchctl print gui/$UID/$id 2>/dev/null | awk '$1=="state"||$1=="pid"{printf "%s=%s ",$1,$3}')"
echo "mode:        $(defaults read $id mode 2>/dev/null || echo 'off (not chosen yet)')"
echo "Claude:      $(grep -c 'ClaudeisMetaba2/claude-hook' ~/.claude/settings.json 2>/dev/null) of 6 lines in settings"
echo "lid switch:  $(ioreg -r -d1 -c IOPMrootDomain | awk -F'= ' '/"SleepDisabled"/{print $2}')"
now=$(date +%s); for f in "$support"/sessions/*; do [ -f "$f" ] && read -r s p t < "$f" && echo "session:     ${f##*/} $s, $((now-t))s ago, $(ps -o comm= -p "$p" | sed 's|.*/||')"; done
echo "activity:"; tail -${1:-8} "$support/activity.log" 2>/dev/null | sed 's/^/  /'
