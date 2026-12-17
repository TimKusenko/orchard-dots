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

QS="$ROOT/home/.config/quickshell/orchard"
assert_file "$QS/config/qmldir"
assert_file "$QS/config/Config.qml"
assert_file "$QS/config/Theme.qml"
assert_file "$QS/shell.qml"
for line in "singleton Config 1.0 Config.qml" "singleton Theme 1.0 Theme.qml"; do
  if grep -qxF "$line" "$QS/config/qmldir" 2>/dev/null; then
    assert_eq "qmldir enthält '$line'" "ja" "ja"
  else
    assert_eq "qmldir enthält '$line'" "ja" "nein"
  fi
done

EX="$ROOT/home/.config/orchard/config.example.json"
assert_file "$EX"
if [ -f "$EX" ] && node "$ROOT/tests/js/example_matches.mjs" "$EX" 2>/dev/null; then
  assert_eq "config.example.json == defaults()" "ja" "ja"
else
  assert_eq "config.example.json == defaults()" "ja" "nein"
fi

ACER="$ROOT/docs/ACER-INSTALLATION.md"
assert_file "$ACER"
for needle in "linux-lts" "caelestia install" "sshd" "zram" "ping -c 3 archlinux.org" "pacman -Q caelestia-shell" "ssh acer true" "quickshell-git" "hyprctl -i 0 configerrors" "nmcli device wifi connect"; do
  if grep -qF -- "$needle" "$ACER" 2>/dev/null; then
    assert_eq "ACER-INSTALLATION enthält '$needle'" "ja" "ja"
  else
    assert_eq "ACER-INSTALLATION enthält '$needle'" "ja" "nein"
  fi
done
if grep -qF "docs/ACER-INSTALLATION.md" "$ROOT/README.md" 2>/dev/null; then
  assert_eq "README verlinkt die Acer-Checkliste" "ja" "ja"
else
  assert_eq "README verlinkt die Acer-Checkliste" "ja" "nein"
fi

finish
