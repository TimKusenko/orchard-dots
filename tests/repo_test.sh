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
for need in openssh rsync jq; do
  if printf '%s\n' "$pk" | grep -qx "$need"; then
    assert_eq "pacman.txt enthält $need" "ja" "ja"
  else
    assert_eq "pacman.txt enthält $need" "ja" "nein"
  fi
done
assert_eq "pacman.txt enthält nur noch Pakete, die Caelestia nicht mitbringt" "jq openssh rsync" "$(printf '%s\n' "$pk" | sort | tr '\n' ' ' | sed 's/ $//')"

# Weg A: Caelestia-Fork liegt in shell/, die eigene Hypr/QML-Schicht ist weg.
assert_file "$ROOT/shell/shell.qml"
assert_not_file "$ROOT/home/.config/hypr"
assert_not_file "$ROOT/home/.config/quickshell/orchard"
assert_not_file "$ROOT/home/.config/orchard"
assert_not_file "$ROOT/home/.local/bin/orchard-profile"
assert_not_file "$ROOT/tests/lua"
assert_not_file "$ROOT/tests/js"
if grep -qF "v2.6.0" "$ROOT/CREDITS.md" 2>/dev/null; then
  assert_eq "CREDITS nennt Caelestia v2.6.0" "ja" "ja"
else
  assert_eq "CREDITS nennt Caelestia v2.6.0" "ja" "nein"
fi
UP="$ROOT/dev/upstream-update.sh"
assert_file "$UP"
bash "$UP" >/dev/null 2>&1
assert_eq "upstream-update.sh ohne Argument: Exit 1" "1" "$?"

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

for t in wunsch fehler; do
  F="$ROOT/.github/ISSUE_TEMPLATE/$t.md"
  assert_file "$F"
  if grep -q '^labels:' "$F" 2>/dev/null; then
    assert_eq "Vorlage $t hat labels-Feld" "ja" "ja"
  else
    assert_eq "Vorlage $t hat labels-Feld" "ja" "nein"
  fi
done
WS="$ROOT/docs/WUNSCH-SCHLEIFE.md"
assert_file "$WS"
if grep -qF "docs/WUNSCH-SCHLEIFE.md" "$ROOT/README.md" 2>/dev/null; then
  assert_eq "README verlinkt die Wunsch-Schleife" "ja" "ja"
else
  assert_eq "README verlinkt die Wunsch-Schleife" "ja" "nein"
fi

finish
