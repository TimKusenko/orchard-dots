#!/usr/bin/env bash
# Prüft den Fehler-Sammler (bin/orchard-bericht) und dass orchard-app/orchard-start Protokolle und Abstürze festhalten.
# Nur Attrappen, eigenes HOME im Wegwerf-Ordner.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
O="$ROOT/orchard"
TMP="$(mktemp -d)" || exit 1
[ -n "$TMP" ] && [ -d "$TMP" ] || exit 1
trap 'rm -rf "$TMP"' EXIT

assert_eq "orchard-bericht ist ausführbar" "ja" "$([ -x "$ROOT/bin/orchard-bericht" ] && echo ja || echo nein)"
if aus="$(env -u XDG_STATE_HOME -u XDG_CONFIG_HOME HOME="$TMP" ORCHARD_TEST_ORDNER="$TMP" PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/bericht_test.py" 2>&1)"; then
  PASSES=$((PASSES + $(printf '%s\n' "$aus" | sed -n 's/^Ran \([0-9]*\) test.*/\1/p')))
  printf '%s\n' "$aus" | tail -n 3
else
  FAILS=$((FAILS + 1))
  printf '%s\n' "$aus" | tail -n 60
fi

# orchard-app: Protokoll bleibt (vorheriges als …vorher.log), Absturz landet beim Fehler-Sammler.
A="$TMP/app" && mkdir -p "$A/bin" "$A/heim"
for n in hyprctl orchard-symbole; do printf '#!/bin/sh\nexit 1\n' >"$A/bin/$n"; done
printf '#!/bin/sh\ncase "$3" in ipc) exit 1;; esac\n[ "$3" = ipc ] && exit 1\ncase "$*" in *" ipc "*) exit 1;; esac\necho "WARN qml: TypeError: kaputt"\nexit "${FAKE_QS_CODE:-0}"\n' >"$A/bin/qs"
printf '#!/bin/sh\necho "$*" >>"%s/bericht.aufrufe"\n' "$A" >"$A/bin/orchard-bericht"
chmod +x "$A"/bin/*
app() { env -u XDG_STATE_HOME -u XDG_CONFIG_HOME HOME="$A/heim" PATH="$A/bin:/usr/bin:/bin" FAKE_QS_CODE="$1" bash "$ROOT/bin/orchard-app" notizen; }
app 0
L="$A/heim/.local/state/orchard"
assert_eq "orchard-app schreibt notizen.log" "ja" "$(grep -q 'TypeError: kaputt' "$L/notizen.log" 2>/dev/null && echo ja || echo nein)"
assert_eq "Normales Ende ist kein Absturz" "nein" "$([ -e "$A/bericht.aufrufe" ] && echo ja || echo nein)"
app 139
assert_eq "Vorheriges Protokoll bleibt erhalten" "ja" "$([ -s "$L/notizen.vorher.log" ] && echo ja || echo nein)"
assert_eq "Absturz geht an orchard-bericht" "absturz notizen 139" "$(cat "$A/bericht.aufrufe" 2>/dev/null)"
assert_eq "Absturz steht im Protokoll" "ja" "$(grep -q 'Ende mit Code 139' "$L/notizen.log" && echo ja || echo nein)"
assert_eq "orchard-app gibt den Code weiter" "139" "$(app 139 >/dev/null; echo $?)"
# Compositor weg (abmelden): Fenster enden mit Fehlercode, das ist kein Absturz.
: >"$A/bericht.aufrufe"
WAYLAND_DISPLAY=weg-$$ XDG_RUNTIME_DIR="$A" app 255 >/dev/null
assert_eq "Ende beim Abmelden ist kein Absturz" "" "$(cat "$A/bericht.aufrufe")"

# Einbau: orchard-start meldet Abstürze und prüft einmal, orchard-aktualisieren prüft nach jedem Update.
assert_eq "orchard-start meldet Absturz" "1" "$(grep -c 'orchard-bericht absturz shell' "$ROOT/bin/orchard-start")"
assert_eq "orchard-start prüft einmal nach dem Start" "1" "$(grep -c 'orchard-bericht pruefen --melden' "$ROOT/bin/orchard-start")"
assert_eq "orchard-aktualisieren prüft nach dem Update" "ja" "$(grep -q '"orchard-bericht", "pruefen", "--melden", "--gruendlich"' "$ROOT/bin/orchard-aktualisieren" && echo ja || echo nein)"
assert_eq "rebuild-detector in der Paketliste" "1" "$(grep -cE '^rebuild-detector( |$)' "$ROOT/packages/pacman.txt")"
assert_eq "Monitor hat die Seite Fehler" "ja" "$(grep -q '{ id: "fehler", symbol: "bug_report"' "$O/monitor.qml" && grep -q 'Fehler {}' "$O/apps/monitor/Monitor.qml" && echo ja || echo nein)"
assert_eq "Fehler-Seite übergibt an den Assistenten" "ja" "$(grep -q '"orchard-app", "assistent"' "$O/apps/monitor/Fehler.qml" && echo ja || echo nein)"
assert_eq "Einstellungen → Über → Fehlerbericht" "ja" "$(grep -q 'befehl: \["orchard-app", "monitor", "fehler"\]' "$O/module/einstellungen/Seiten.qml" && echo ja || echo nein)"
assert_eq "Vorgabe fehler.mitteilung" "True" "$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["fehler"]["mitteilung"])' "$O/standard.json")"
assert_eq "Reparaturen: makepkg/yay nie mit sudo" "" "$(grep -nE 'sudo (makepkg|yay|paru)' "$ROOT/bin/orchard-bericht" || true)"
finish
