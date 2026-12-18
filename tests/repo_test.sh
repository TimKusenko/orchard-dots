#!/usr/bin/env bash
# Prüft das Repo-Grundgerüst.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"

assert_file "$ROOT/LICENSE"
assert_file "$ROOT/README.md"
assert_file "$ROOT/CREDITS.md"
assert_file "$ROOT/packages/pacman.txt"
assert_not_file "$ROOT/packages/aur.txt" # AUR-Pakete installiert install.sh direkt (caelestia-cli, caelestia-shell)

if [ -f "$ROOT/LICENSE" ] && grep -q "GNU AFFERO GENERAL PUBLIC LICENSE" "$ROOT/LICENSE"; then
  assert_eq "LICENSE ist AGPL" "ja" "ja"
else
  assert_eq "LICENSE ist AGPL" "ja" "nein"
fi

strip() { sed -e 's/#.*//' -e 's/[[:space:]]*$//' -e '/^$/d' "$1" 2>/dev/null; }

dups="$(strip "$ROOT/packages/pacman.txt" | sort | uniq -d | tr '\n' ' ')"
assert_eq "keine Duplikate in pacman.txt" "" "$dups"

pk="$(strip "$ROOT/packages/pacman.txt")"
for need in openssh rsync jq inter-font; do
  if printf '%s\n' "$pk" | grep -qx "$need"; then
    assert_eq "pacman.txt enthält $need" "ja" "ja"
  else
    assert_eq "pacman.txt enthält $need" "ja" "nein"
  fi
done
assert_eq "pacman.txt enthält nur noch Pakete, die Caelestia nicht mitbringt" "inter-font jq openssh rsync" "$(printf '%s\n' "$pk" | sort | tr '\n' ' ' | sed 's/ $//')"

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

# Task 7: Desktop-Symbole
DI="$ROOT/shell/modules/background/DesktopIcons.qml"
OC="$ROOT/shell/services/OrchardConfig.qml"
OJ="$ROOT/overlay/caelestia/orchard.json"
assert_file "$DI"
assert_file "$OC"
assert_file "$OJ"
if grep -qF 'source: Qt.resolvedUrl("DesktopIcons.qml")' "$ROOT/shell/modules/background/Background.qml" 2>/dev/null; then
  assert_eq "Background.qml lädt DesktopIcons per source (Fehler bleibt im Loader)" "ja" "ja"
else
  assert_eq "Background.qml lädt DesktopIcons per source (Fehler bleibt im Loader)" "ja" "nein"
fi
if command -v jq >/dev/null 2>&1; then
  assert_eq "orchard.json: gültiges JSON mit 4 Schlüsseln" "enabled iconSize path showHidden" \
    "$(jq -r '.desktopIcons | keys | join(" ")' "$OJ" 2>/dev/null)"
  assert_eq "orchard.json: Standardwerte" "true ~/Desktop 56 false" \
    "$(jq -r '.desktopIcons | "\(.enabled) \(.path) \(.iconSize) \(.showHidden)"' "$OJ" 2>/dev/null)"
else
  echo "Hinweis: jq nicht installiert – orchard.json-Prüfung übersprungen"
fi
for f in "$DI" "$OC"; do
  if grep -qF "Orchard-Ergänzung zu Caelestia (GPL-3.0); dieses Repo: AGPL-3.0" "$f" 2>/dev/null; then
    assert_eq "Lizenz-Kopf in $(basename "$f")" "ja" "ja"
  else
    assert_eq "Lizenz-Kopf in $(basename "$f")" "ja" "nein"
  fi
done
if grep -qF "DesktopIcons.qml" "$ROOT/CREDITS.md" 2>/dev/null; then
  assert_eq "CREDITS nennt die Desktop-Symbole" "ja" "ja"
else
  assert_eq "CREDITS nennt die Desktop-Symbole" "ja" "nein"
fi
if grep -qF "orchard-style" "$ROOT/README.md" && grep -qF "orchard-style" "$ROOT/docs/ACER-TEST.md"; then
  assert_eq "README und Prüfblock nennen orchard-style" "ja" "ja"
else
  assert_eq "README und Prüfblock nennen orchard-style" "ja" "nein"
fi
assert_eq "styles/: keine Apple-Schriften, -Bilder oder -Symbole" "" \
  "$(find "$ROOT/styles" -type f ! -name '*.json' ! -name '*.lua' ! -name '*.txt' ! -name '.DS_Store'; grep -rliE 'SF Pro|SF Mono|San Francisco|New York' "$ROOT/styles")"
assert_file "$ROOT/docs/ACER-TEST.md"
if grep -qF "docs/ACER-TEST.md" "$ROOT/README.md" 2>/dev/null; then
  assert_eq "README verlinkt den Acer-Prüfblock" "ja" "ja"
else
  assert_eq "README verlinkt den Acer-Prüfblock" "ja" "nein"
fi
if command -v qmllint >/dev/null 2>&1; then
  qmllint "$DI" "$OC" >/dev/null 2>&1
  assert_eq "qmllint auf neue QML-Dateien" "0" "$?"
else
  echo "Hinweis: qmllint nicht installiert – übersprungen"
fi

finish
