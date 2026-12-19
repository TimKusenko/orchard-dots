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

# Der Caelestia-Fork liegt in shell/, die eigene Hypr/QML-Schicht ist weg.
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

# nennt <datei> <text>: ja, wenn der Text wörtlich in der Datei steht
nennt() { if grep -qF -- "$2" "$1" 2>/dev/null; then echo ja; else echo nein; fi; }

ARCH="$ROOT/docs/arch-installation.md"
assert_file "$ARCH"
for needle in "linux-lts" "caelestia install" "sshd" "zram" "ping -c 3 archlinux.org" "pacman -Q caelestia-shell" "ssh mein-pc true" "quickshell-git" "hyprctl -i 0 configerrors" "nmcli device wifi connect"; do
  assert_eq "arch-installation.md enthält '$needle'" "ja" "$(nennt "$ARCH" "$needle")"
done
assert_file "$ROOT/docs/testing.md"
assert_file "$ROOT/CONTRIBUTING.md"
# Beide README-Fassungen verlinken einander und dieselben Seiten.
assert_file "$ROOT/README.de.md"
assert_eq "README.md verlinkt README.de.md" "ja" "$(nennt "$ROOT/README.md" "(README.de.md)")"
assert_eq "README.de.md verlinkt README.md" "ja" "$(nennt "$ROOT/README.de.md" "(README.md)")"
for r in README.md README.de.md; do
  for ziel in docs/arch-installation.md docs/testing.md CONTRIBUTING.md CREDITS.md LICENSE; do
    assert_eq "$r verlinkt $ziel" "ja" "$(nennt "$ROOT/$r" "($ziel)")"
  done
  for wort in orchard-style orchard-apps orchard-wallpapers orchard-shell uninstall.sh zuruecksetzen.sh; do
    assert_eq "$r nennt $wort" "ja" "$(nennt "$ROOT/$r" "$wort")"
  done
done
assert_eq "beide README haben gleich viele Abschnitte" "$(grep -cE '^#{2,3} ' "$ROOT/README.md")" "$(grep -cE '^#{2,3} ' "$ROOT/README.de.md")"
assert_eq "testing.md nennt orchard-style" "ja" "$(nennt "$ROOT/docs/testing.md" orchard-style)"

for t in wunsch fehler; do
  F="$ROOT/.github/ISSUE_TEMPLATE/$t.md"
  assert_file "$F"
  if grep -q '^labels:' "$F" 2>/dev/null; then
    assert_eq "Vorlage $t hat labels-Feld" "ja" "ja"
  else
    assert_eq "Vorlage $t hat labels-Feld" "ja" "nein"
  fi
done
# Desktop-Symbole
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
# Eigene QML-Dateien von Orchard (DesktopIcons, Leiste, Dock, Karussell, Einstellungsseite)
NEU=("$DI" "$OC" "$ROOT/shell/modules/nexus/pages/OrchardPage.qml" "$ROOT"/shell/modules/orchard/*.qml)
assert_eq "eigene QML-Dateien vorhanden" "ja" "$([ "${#NEU[@]}" -ge 9 ] && echo ja || echo "nein (${#NEU[@]})")"
for m in TopBar Dock Carousel OrchardShortcuts; do
  assert_eq "shell.qml lädt $m per Loader (Fehler bleibt im Loader)" "ja" "$(nennt "$ROOT/shell/shell.qml" "Qt.resolvedUrl(\"modules/orchard/$m.qml\")")"
done
SH="$ROOT/shell/assets/shaders/orchard-transition.frag"
assert_file "$SH"
assert_file "$SH.qsb"
assert_eq "Übergangs-Shader nennt Serpantinum" "ja" "$(nennt "$SH" "Serpantinum")"
if command -v jq >/dev/null 2>&1; then
  # Die Vorgaben stehen in orchard.json und in OrchardConfig.qml; jeder Schlüssel muss dort vorkommen.
  fehlend=""
  while IFS= read -r k; do
    grep -qE "property [A-Za-z<>]+ $k(:|\$)" "$OC" || grep -qE "(^|[^A-Za-z])$k *:" "$OC" || fehlend="$fehlend $k"
  done < <(jq -r 'to_entries[] | .key, (.value | keys[])' "$OJ")
  assert_eq "orchard.json: nur Schlüssel, die OrchardConfig.qml kennt" "" "$fehlend"
  assert_eq "orchard.json: gültiges JSON mit 4 Schlüsseln" "enabled iconSize path showHidden" \
    "$(jq -r '.desktopIcons | keys | join(" ")' "$OJ" 2>/dev/null)"
  assert_eq "orchard.json: Standardwerte" "true ~/Desktop 56 false" \
    "$(jq -r '.desktopIcons | "\(.enabled) \(.path) \(.iconSize) \(.showHidden)"' "$OJ" 2>/dev/null)"
else
  echo "Hinweis: jq nicht installiert – orchard.json-Prüfung übersprungen"
fi
for f in "${NEU[@]}"; do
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
assert_eq "styles/: keine Apple-Schriften, -Bilder oder -Symbole" "" \
  "$(find "$ROOT/styles" -type f ! -name '*.json' ! -name '*.lua' ! -name '*.txt' ! -name '.DS_Store'; grep -rliE 'SF Pro|SF Mono|San Francisco|New York' "$ROOT/styles")"
if command -v qmllint >/dev/null 2>&1; then
  # Quickshell und Caelestia fehlen außerhalb von Arch, deshalb zählen nur Syntaxfehler.
  assert_eq "qmllint: keine Syntaxfehler in eigenen QML-Dateien" "" "$(qmllint "${NEU[@]}" 2>&1 | grep -iE '\[syntax|^Error')"
else
  echo "Hinweis: qmllint nicht installiert – übersprungen"
fi

# --- Nichts Persönliches in den Dateien ------------------------------------------------
# Gesucht wird nach Mustern, nie nach bestimmten Namen. Absichtliche Beispiele im Repo
# nutzen die Platzhalter unten. shell/ ist fremder Code: geprüft werden dort nur unsere Dateien.
PLATZHALTER='user|username|name|nutzer|dein-name|dein-nutzer|your-name|youruser'
persoenliches() { # persoenliches <datei…>: Treffer als datei:zeile:fund
  # Home-Ordner mit Nutzernamen
  grep -noHIE '/(Users|home)/[A-Za-z0-9_][A-Za-z0-9._-]*' "$@" | grep -viE "/(Users|home)/($PLATZHALTER)\$"
  # Rechnernamen aus dem Heimnetz
  grep -noHIE '[A-Za-z0-9-]+\.(local|fritz\.box)([^A-Za-z0-9_-]|$)' "$@"
  # E-Mail-Adressen; git@ ist die SSH-Adresse von Git-Servern, example.* ist reserviert
  grep -noHIE '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+(\.[A-Za-z0-9-]+)*\.[A-Za-z]{2,}' "$@" |
    grep -vE ':git@[a-z.]+$|@([a-z0-9-]+\.)*example\.(com|org|net)$'
  # Schlüssel und Tokens (GitHub, OpenAI/Anthropic, AWS, Slack, Google, SSH)
  grep -noHIE -e '-----BEGIN [A-Z ]*PRIVATE KEY' -e 'gh[pousr]_[A-Za-z0-9]{20,}' -e 'github_pat_[A-Za-z0-9_]{20,}' \
    -e '(^|[^A-Za-z0-9])sk-[A-Za-z0-9_-]{20,}' -e 'AKIA[0-9A-Z]{16}' -e 'xox[abprs]-[A-Za-z0-9-]{10,}' \
    -e 'AIza[0-9A-Za-z_-]{35}' -e 'ssh-(ed25519|rsa) AAAA[A-Za-z0-9+/]+' "$@"
  return 0
}

# Gegenprobe: Die Prüfung findet erfundene Beispiele. Sie werden hier zusammengesetzt, damit
# diese Datei selbst sauber bleibt.
PROBE="$(mktemp -d)"
trap 'rm -rf "$PROBE"' EXIT
N=erika
viele="$(printf 'a%.0s' 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15 16 17 18 19 20)"
i=0
for fund in "/Users/$N/x" "cd /home/$N" "ssh $N-pc.""local" "http://router.""fritz.box/" "$N@""beispiel.de" \
  "-----BEGIN OPENSSH ""PRIVATE KEY-----" "ghp_""$viele" "key=sk-""$viele" "ssh-ed25519 ""AAAAC3"; do
  i=$((i + 1))
  printf 'davor\n%s\n' "$fund" >"$PROBE/fund"
  assert_eq "Prüfung findet Beispiel $i ($fund)" "1" "$(persoenliches "$PROBE/fund" | grep -c ':2:')"
done
cat >"$PROBE/erlaubt" <<'ERLAUBT'
/home/user/x /Users/name ~/.local/bin $ROOT/home/.local/bin nutzer@192.168.x.x
git@github.com:a/b.git name@example.org 1.0.local_x
ERLAUBT
assert_eq "Prüfung lässt Platzhalter und ~/.local in Ruhe" "" "$(persoenliches "$PROBE/erlaubt")"

# Alles, was im Repo liegt oder mit „git add“ hineinkäme; ohne git jede Datei.
repo_dateien() {
  if git -C "$ROOT" rev-parse --git-dir >/dev/null 2>&1; then
    git -C "$ROOT" ls-files -z --cached --others --exclude-standard
  else
    (cd "$ROOT" && find . -name .superpowers -prune -o -type f ! -name .DS_Store -print0) | sed 's|\./||g'
  fi
}
EIGENE=()
while IFS= read -r -d '' f; do
  case "$f" in
    shell/modules/background/Background.qml | shell/modules/background/DesktopIcons.qml | shell/services/OrchardConfig.qml) ;;
    shell/modules/orchard/* | shell/modules/nexus/pages/OrchardPage.qml | shell/assets/shaders/orchard-transition.frag) ;;
    shell/*) continue ;;
  esac
  if [ -f "$ROOT/$f" ]; then EIGENE+=("$ROOT/$f"); fi
done < <(repo_dateien)
assert_eq "Prüfung bekommt die eigenen Dateien zu sehen" "ja" "$([ "${#EIGENE[@]}" -ge 30 ] && echo ja || echo "nein (${#EIGENE[@]})")"
assert_eq "keine persönlichen Daten in eigenen Dateien" "" "$(persoenliches "${EIGENE[@]}" | sed "s|^$ROOT/||" | sort -u)"

finish
