#!/usr/bin/env bash
# Wacht grob über den Speicher (docs/leistung.md): nichts Unsichtbares wird beim Start geladen,
# geschlossene Flächen werden freigegeben, alle Fühler eines Bildschirms teilen sich ein Fenster,
# Xwayland ist abschaltbar, das Messwerkzeug läuft.
set -uo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
O="$ROOT/orchard"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
ja() { if "$@"; then echo ja; else echo nein; fi; }

# --- Beim Start nichts laden, was man nicht sieht ---
SHELL_QML="$O/shell.qml"
# Jede Fläche (Teil) lädt erst beim Öffnen und wird nach dem Schließen wieder freigegeben.
assert_eq "Flächen laden erst beim Öffnen" "ja" "$(ja grep -q 'property bool gebraucht: false' "$SHELL_QML")"
assert_eq "Flächen: active hängt am Öffnen" "ja" "$(ja grep -q 'active: an && gebraucht' "$SHELL_QML")"
assert_eq "Flächen werden nach dem Schließen freigegeben" "ja" "$(ja grep -q 'onTriggered: teil.gebraucht = false' "$SHELL_QML")"
assert_eq "beschäftigte Flächen bleiben" "ja" "$(ja grep -q 'teil.item?.beschaeftigt' "$SHELL_QML")"
# Alle Flächen der Liste in Flaechen.qml (außer den Einstellungen, die ein eigenes Fenster haben) stehen als Teil in shell.qml.
for f in suche schnellzugriff bilder ausschalten uebersicht programme randlinks randrechts assistent mitteilungen; do
  assert_eq "Fläche $f ist ein Teil" "ja" "$(ja grep -q "name: \"$f\"" "$SHELL_QML")"
done
assert_eq "Einstellungen nur, solange offen" "ja" "$(ja grep -q 'active: Flaechen.offen === "einstellungen"' "$SHELL_QML")"
assert_eq "Lichtband nur, solange Musik spielt" "ja" "$(ja grep -q 'Spektrum.spielt' "$SHELL_QML")"
assert_eq "Widgets nur mit Widgets" "ja" "$(ja grep -q 'widgets.liste", \[\]).length > 0' "$SHELL_QML")"
assert_eq "Fensterübersicht nur bei Bedarf" "ja" "$(ja grep -q 'active: wurzel.fensterSchirm !== ""' "$O/module/raender/Ecken.qml")"
# Keine Fläche wird direkt (ohne Loader) in shell.qml angelegt.
for t in Suche Schnellzugriff Bilder Ausschalten Uebersicht AlleProgramme Randflaeche Assistent Zentrale Einstellungsfenster Fensterwahl; do
  assert_eq "$t steht in einem Loader" "1" "$(awk -v t="$t" '
    /LazyLoader \{|Teil \{/ { tiefe = 1; next }
    tiefe > 0 { if ($0 ~ /\{/) tiefe++; if ($0 ~ /\}/) tiefe--; }
    $1 == t" {" || $1 == t"{" { if (tiefe > 0) im++; else frei++ }
    END { print (frei == 0 && im <= 1) ? 1 : 0 }' "$SHELL_QML")"
done

# --- Ein Fenster für alle Fühler eines Bildschirms ---
assert_eq "Fühler sind kein eigenes Fenster" "nein" "$(ja grep -q '^PanelWindow' "$O/module/raender/Fuehler.qml")"
assert_eq "Ecken sind kein eigenes Fenster" "nein" "$(ja grep -q '^PanelWindow' "$O/module/raender/Ecke.qml")"
assert_eq "Raender ist das eine Fenster" "ja" "$(ja grep -q '^PanelWindow' "$O/module/raender/Raender.qml")"
assert_eq "shell.qml legt Fühler nicht einzeln an" "0" "$(grep -c 'Fuehler {' "$SHELL_QML")"
assert_eq "Ecken legen keine Fenster an" "0" "$(grep -c 'PanelWindow\|Ecke {' "$O/module/raender/Ecken.qml")"
assert_eq "Maske lässt nur die Fühler durch" "ja" "$(ja grep -q 'regions: bereiche.instances' "$O/module/raender/Raender.qml")"
# Höchstens so viele Fenster sind beim Start sichtbar: Hintergrund, Leiste, Dock, Fühler, Widgets (je Bildschirm).
fenster="$(grep -l '^PanelWindow\|^FloatingWindow' "$O"/module/*/*.qml | wc -l | tr -d ' ')"
assert_eq "Zahl der Fenster-Dateien bleibt im Blick (bei neuen: in docs/leistung.md begründen)" "10" "$fenster"

# --- Einstellungen ---
assert_eq "Vorgaben leistung" '{"freigeben": 30, "xwayland": true}' "$(python3 -c 'import json,sys; print(json.dumps(json.load(open(sys.argv[1]))["leistung"]))' "$O/standard.json")"
for w in leistung.freigeben leistung.xwayland; do
  assert_eq "Einstellungszeile $w" "1" "$(grep -c "w: \"$w\"" "$O/module/einstellungen/Seiten.qml")"
done
assert_eq "Hypr schreibt xwayland" "ja" "$(ja grep -q '\["xwayland", Einstellungen.wert("leistung.xwayland", true)' "$O/dienste/Hypr.qml")"

# --- Xwayland abschaltbar (hyprland.lua mit Attrappe) ---
if command -v lua >/dev/null 2>&1; then
  H="$TMP/h"
  mkdir -p "$H/.config/orchard" "$H/.config/hypr" "$H/etc"
  cp "$ROOT/hypr/belegung.lua" "$H/.config/hypr/"
  lauf() { HOME="$H" XDG_CONFIG_HOME="" lua "$ROOT/tests/hypr_attrappe.lua" "$ROOT/hypr/hyprland.lua" "$H" 2>&1; }
  assert_eq "Xwayland ist vorgegeben an" "ja" "$(ja grep -qx 'config.xwayland.enabled=true' <<<"$(lauf)")"
  echo 'return { xwayland = false }' >"$H/.config/orchard/hypr-werte.lua"
  assert_eq "Xwayland lässt sich abschalten" "ja" "$(ja grep -qx 'config.xwayland.enabled=false' <<<"$(lauf)")"
  echo 'return { xwayland = "nein" }' >"$H/.config/orchard/hypr-werte.lua"
  assert_eq "falscher Typ: Xwayland bleibt an" "ja" "$(ja grep -qx 'config.xwayland.enabled=true' <<<"$(lauf)")"
else
  echo "Hinweis: lua nicht installiert – Xwayland-Prüfung übersprungen"
fi

# --- Messwerkzeug ---
assert_eq "dev/speicher.sh ist gültiges bash" "ja" "$(ja bash -n "$ROOT/dev/speicher.sh")"
if [ -r /proc/self/smaps_rollup ]; then
  # Ohne laufende Shell: zeigt trotzdem free -m und die größten Prozesse.
  AUS="$(ORCHARD_QS="qs -p $TMP/gibtsnicht" bash "$ROOT/dev/speicher.sh" jetzt 2>&1)"
  assert_eq "Momentaufnahme zeigt free -m" "ja" "$(ja grep -q 'free -m benutzt:' <<<"$AUS")"
  assert_eq "Momentaufnahme zeigt Prozesse" "ja" "$(ja grep -q 'PSS MB' <<<"$AUS")"
else
  echo "Hinweis: kein /proc mit smaps_rollup – Momentaufnahme übersprungen"
fi

# --- App-Start schnell halten (Messung 28.12.: ~80 ms je App gespart) ---
# Der gemeinsame Dienst Ki darf den Assistenten nicht importieren: sonst übersetzt jede App beim Start
# das ganze Assistenten-Modul mit (qs.dienste lädt alle Singletons). Geladen wird erst bei Bedarf.
assert_eq "Ki lädt den Assistenten erst bei Bedarf" "nein" "$(ja grep -q '^import qs.apps.assistent' "$O/dienste/Ki.qml")"
assert_eq "Ki: Leitung über LazyLoader-Pfad" "ja" "$(ja grep -q 'Quickshell.shellPath("apps/assistent/Leitung.qml")' "$O/dienste/Ki.qml")"
# orchard-app fragt nur per IPC, wenn pgrep die App findet, und liest das Symbolthema ohne Python.
assert_eq "orchard-app: pgrep vor IPC" "ja" "$(ja grep -q 'pgrep -u' "$ROOT/bin/orchard-app")"
mkdir -p "$TMP/st/orchard" "$TMP/icons/Testthema" "$TMP/bin"
printf 'Testthema\n' >"$TMP/st/orchard/symbolthema"; : >"$TMP/icons/Testthema/index.theme"
printf '#!/bin/sh\necho "$QS_ICON_THEME" >"%s/thema"\n' "$TMP" >"$TMP/bin/qs"
printf '#!/bin/sh\necho python >"%s/thema"\n' "$TMP" >"$TMP/bin/orchard-symbole"
chmod +x "$TMP/bin/qs" "$TMP/bin/orchard-symbole"
env -u WAYLAND_DISPLAY HOME="$TMP" XDG_STATE_HOME="$TMP/st" XDG_DATA_HOME="$TMP" PATH="$TMP/bin:/usr/bin:/bin" \
  bash "$ROOT/bin/orchard-app" rechner >/dev/null 2>&1
assert_eq "orchard-app: Symbolthema ohne Python" "Testthema" "$(cat "$TMP/thema" 2>/dev/null)"

finish
