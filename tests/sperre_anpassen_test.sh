#!/usr/bin/env bash
# Sperrbildschirm anpassen (Welle 9): Bearbeiten-Modus nur aus der entsperrten Sitzung, echte Sperre unverändert sicher.
set -uo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$REPO/tests/lib.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
D="$REPO/orchard/module/sperre"
S="$D/Sperre.qml"
A="$D/SperreAnpassen.qml"

if command -v node >/dev/null 2>&1; then
  { sed '/^\.pragma/d' "$D/anpassen.js"; cat <<'JS'; } >"$TMP/a.js"
const f = [
  [uhrLage(0.1, 0.5), "links"], [uhrLage(0.9, 0.1), "rechts"], [uhrLage(0.5, 0.1), "oben"], [uhrLage(0.5, 0.5), "mitte"],
  [uhrLage(NaN, 0.5), "oben"], [uhrLage(1.4, 0.2), "oben"],
  [feldLage(0.1, 0.9), "links"], [feldLage(0.5, 0.9), "unten"], [feldLage(0.6, 0.5), "mitte"], [feldLage(-1, 0), "unten"]
];
const i = f.findIndex(([ist, soll]) => ist !== soll);
console.log(i < 0 ? "gut" : "Fall " + i + ": " + f[i][0]);
JS
  assert_eq "Einrasten nach dem Ziehen" "gut" "$(node "$TMP/a.js" 2>&1)"
else
  echo "Hinweis: node fehlt – Rechnungen übersprungen"
fi

# Sicherheit: nur entsperrt, beim Sperren zu, keine Sperre im Bearbeiten-Modus.
assert_eq "Anpassen verweigert, solange gesperrt" "1" "$(grep -c 'if (sperre.locked || Flaechen.gesperrt)' "$S")"
assert_eq "Loader nur entsperrt aktiv" "1" "$(grep -c 'active: wurzel.anpassen && !sperre.locked && !Flaechen.gesperrt' "$S")"
assert_eq "Sperren schließt den Bearbeiten-Modus zuerst" "anpassen = false;" "$(grep -A1 '^    function sperren() {' "$S" | sed -n '2s/^ *//p')"
assert_eq "IPC meldet „gesperrt“" "1" "$(grep -c 'return wurzel.oeffneAnpassen() ? "ok" : "gesperrt";' "$S")"
assert_eq "Bearbeiten ist keine Sitzungssperre und keine Anmeldung" "0 0 0" \
  "$(grep -c 'WlSessionLock {' "$A") $(grep -c 'PamContext' "$A") $(grep -c 'Medien.spieler\|Mitteilungen.verlauf' "$A")"
assert_eq "zeigt die echte Ansicht nur als Vorschau (Beispieldaten)" "1" "$(grep -c 'vorschau: true' "$A")"
assert_eq "die echte Sperre kennt keinen Bearbeiten-Modus" "0" "$(sed -n '/WlSessionLock {/,/^    }/p' "$S" | grep -c 'SperreAnpassen\|vorschau')"
# Abbrechen stellt jeden geänderten Schlüssel wieder her; jeder Schlüssel hat eine Vorgabe in standard.json.
assert_eq "Abbrechen stellt zurück" "1" "$(grep -c 'Einstellungen.setze(k, vorher\[k\]);' "$A")"
FEHLT="$(python3 - "$A" "$REPO/orchard/standard.json" <<'PY'
import json, re, sys
q = open(sys.argv[1], encoding="utf-8").read()
s = json.load(open(sys.argv[2], encoding="utf-8"))
liste = json.loads(re.search(r'readonly property var schluessel: (\[[^\]]*\])', q).group(1))
benutzt = set(re.findall(r'"((?:sperre|anmeldung)\.[A-Za-z]+)"', q)) - {"anmeldung.anzeigeName"}  # nur gelesen
def da(k):
    a, b = k.split(".")
    return b in s.get(a, {})
print(" ".join(sorted([k for k in liste if not da(k)] + [k for k in benutzt if k not in liste])))
PY
)"
assert_eq "alle Schlüssel bekannt und in Abbrechen enthalten" "" "$FEHLT"
# Einstiege
assert_eq "Knopf „Anpassen“ in den Einstellungen" "1" "$(grep -c '"ipc", "call", "sperre", "anpassen"' "$REPO/orchard/module/einstellungen/AnmeldungVorschau.qml")"
assert_eq "Aktion in der Suche" "1" "$(grep -c 'id: "sperreAnpassen"' "$REPO/orchard/module/suche/Aktionen.qml")"
finish
