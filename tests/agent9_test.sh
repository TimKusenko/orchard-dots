#!/usr/bin/env bash
# Echter Agent (Welle 9): Absicht, Rückfragen, neue Werkzeuge, Hintergrund-Aufgaben, Motoren, Stimme – nur Attrappen.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
aus="$(PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/agent9_test.py" "$ROOT" "$TMP" 2>&1)"
assert_eq "Agent Welle 9" "0" "$?"
printf '%s\n' "$aus"
# Rückfrage-Knöpfe in allen drei Ansichten des Gesprächs.
A="$ROOT/orchard/apps/assistent"
assert_eq "Nachricht kennt Antwort-Knöpfe" "1" "$(grep -c 'required property string optionen' "$A/Nachricht.qml")"
assert_eq "Leitung reicht Knöpfe weiter" "2" "$(grep -c 'optionen:' "$A/Leitung.qml")"
for d in "$A/Chat.qml" "$ROOT/orchard/module/eingabe/Eingabe.qml" "$ROOT/orchard/module/assistent/Assistent.qml"; do
  assert_eq "Knopf sendet Antwort: ${d##*/}" "1" "$(grep -c 'onWaehle:' "$d")"
done
# Agent-Seite in der App: Briefing, Aufträge, Erweiterungen (erst ansehen, dann einschalten), Gemerktes.
assert_eq "Agent-Seite in der Seitenleiste" "1" "$(grep -c '"agent", "smart_toy"' "$A/Seitenleiste.qml")"
assert_eq "Agent-Seite im Fenster" "1" "$(grep -c 'AgentSeite {}' "$ROOT/orchard/assistent.qml")"
assert_eq "Einschalten erst nach Ansehen" "1" "$(grep -c 'enabled: erw.modelData.aktiv || wurzel.gezeigt === erw.schluessel' "$A/AgentSeite.qml")"
assert_eq "Kein Zeitgeber auf der Agent-Seite" "0" "$(grep -c 'Timer {' "$A/AgentSeite.qml")"
# Motoren: Auswahl mit Ressourcen, Einrichtung per Oberfläche, nichts Fremdes im Repo.
assert_eq "Motor-Karten zeigen Ressourcen" "1" "$(grep -c '"memory", Sprache.t("RAM' "$A/Motoren.qml")"
assert_eq "Motor-Einstellung hat Vorgabe" "1" "$(grep -c '"motor": "auto"' "$ROOT/orchard/standard.json")"
assert_eq "Motor-Einstellung in Seiten" "1" "$(grep -c 'w: "assistent.motor"' "$ROOT/orchard/module/einstellungen/Seiten.qml")"
assert_eq "Motoren in CREDITS" "1" "$(grep -c 'Hermes Agent.*Pi.*OpenClaw' "$ROOT/CREDITS.md")"
assert_eq "Kein fremdes Motorpaket im Repo" "0" "$(git -C "$ROOT" ls-files | grep -c -E '(hermes_agent|pi-coding-agent|openclaw).*\.(whl|tgz)$')"
finish
