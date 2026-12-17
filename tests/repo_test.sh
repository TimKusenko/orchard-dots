#!/usr/bin/env bash
# Prüft das Repo-Grundgerüst.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"

assert_file "$ROOT/LICENSE"
assert_file "$ROOT/README.md"
assert_file "$ROOT/CREDITS.md"
assert_file "$ROOT/packages/pacman.txt"
assert_file "$ROOT/packages/aur.txt"

if [ -f "$ROOT/LICENSE" ] && grep -q "GNU AFFERO GENERAL PUBLIC LICENSE" "$ROOT/LICENSE"; then
  assert_eq "LICENSE ist AGPL" "ja" "ja"
else
  assert_eq "LICENSE ist AGPL" "ja" "nein"
fi

strip() { sed -e 's/#.*//' -e 's/[[:space:]]*$//' -e '/^$/d' "$1" 2>/dev/null; }

for f in pacman aur; do
  p="$ROOT/packages/$f.txt"
  dups="$(strip "$p" | sort | uniq -d | tr '\n' ' ')"
  assert_eq "keine Duplikate in $f.txt" "" "$dups"
done

pk="$(strip "$ROOT/packages/pacman.txt")"
for need in hyprland hyprlock hypridle quickshell jq rsync inter-font; do
  if printf '%s\n' "$pk" | grep -qx "$need"; then
    assert_eq "pacman.txt enthält $need" "ja" "ja"
  else
    assert_eq "pacman.txt enthält $need" "ja" "nein"
  fi
done

finish
