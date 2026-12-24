#!/bin/bash
# Fails if anything about the person or the Mac publishing this would be shared.
# It looks up those details on this Mac, so it doesn't contain any itself. Run it after scripts/build.sh.
cd "$(dirname "$0")/.." || exit 1
fail=0; T=$(mktemp -d); trap 'hdiutil detach -quiet "$T/disk" 2>/dev/null; rm -rf "$T"' EXIT
bad() { echo "FOUND: $1"; fail=1; }

{ id -un; id -F; hostname -s; scutil --get ComputerName; git config --global user.name; git config --global user.email
  gh api user --jq '.login, (.name // empty)'
  system_profiler SPHardwareDataType | sed -n 's/.*\(Serial Number\|Hardware UUID\|Provisioning UDID\).*: //p'
  # Words every Mac has, and the names of build machines, aren't personal.
} 2>/dev/null | awk 'length($0) >= 5' | grep -vixE 'runner|admin|macbook|localhost|claudeismetaba2' | sort -fu > "$T/details"
echo /Users/ >> "$T/details"
echo "looking for $(wc -l < "$T/details" | tr -d ' ') details"

git ls-files -co --exclude-standard -z | xargs -0 grep -liF -f "$T/details" | while read -r f; do
  # Saying "/Users/" is fine in this test and the one that checks the app.
  case "$f" in Tests/privacy_test.sh|Tests/package_test.sh) grep -iF -f <(grep -v '^/Users/$' "$T/details") "$f" >/dev/null || continue ;; esac
  echo "$f"
done > "$T/files"
while read -r f; do bad "personal detail in $f"; done < "$T/files"

git log --format='%an%n%ae%n%cn%n%ce%n%B' 2>/dev/null | grep -qiF -f "$T/details" && bad "personal detail in the names or notes of saved versions"
for c in $(git rev-list HEAD 2>/dev/null); do
  git grep -qiF -f <(grep -v '^/Users/$' "$T/details") "$c" && bad "personal detail in the files of saved version ${c:0:7}"
done

# A clean picture has its pixels, colours and resolution, and nothing else.
for p in images/*.png; do
  extra=$(python3 -I -c '
import struct, sys
b = open(sys.argv[1], "rb").read(); i = 8; found = []
while i < len(b):
    n, t = struct.unpack(">I4s", b[i:i+8]); i += 12 + n
    if t.decode() not in ("IHDR", "PLTE", "IDAT", "IEND", "sRGB", "gAMA", "cHRM", "pHYs", "tRNS") and not (t == b"eXIf" and n <= 120): found.append(t.decode())
print(" ".join(found))' "$p")
  [ -n "$extra" ] && bad "hidden details in $p ($extra)"
done

mkdir "$T/disk" && hdiutil attach -quiet -nobrowse -readonly -mountpoint "$T/disk" build/ClaudeisMetaba2.dmg || bad "no download to check, run scripts/build.sh first"
grep -rlaiF -f "$T/details" "$T/disk" 2>/dev/null | while read -r f; do echo "${f#"$T/disk/"}"; done > "$T/app"
while read -r f; do bad "personal detail in the download: $f"; done < "$T/app"

[ $fail = 0 ] && echo "nothing personal found"; exit $fail
