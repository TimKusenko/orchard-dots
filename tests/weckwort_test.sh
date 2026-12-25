#!/usr/bin/env bash
# Prüft das Weckwort (bin/orchard-weckwort, Dienst, Einbau in Assistent und Einstellungen) – ohne Mikrofon und ohne Netz.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
aus="$(PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/weckwort_test.py" "$ROOT" "$TMP" 2>&1)"
assert_eq "Weckwort-Helfer" "0" "$?"
printf '%s\n' "$aus"

S="$ROOT/systemd/orchard-weckwort.service"
assert_eq "Helfer ist ausführbar" "ja" "$([ -x "$ROOT/bin/orchard-weckwort" ] && echo ja)"
assert_eq "Dienst ruft lauschen" "1" "$(grep -c '^ExecStart=%h/.local/bin/orchard-weckwort lauschen$' "$S")"
assert_eq "Dienst mit niedriger Priorität" "1" "$(grep -c '^Nice=10$' "$S")"
assert_eq "Dienst ohne Netz" "1" "$(grep -c '^RestrictAddressFamilies=AF_UNIX$' "$S")"
assert_eq "Dienst gedeckelt" "1" "$(grep -c '^MemoryMax=' "$S")"
assert_eq "Dienst nicht als root" "0" "$(grep -c '^User=root' "$S")"
# Vorgabe aus (Mikrofon, Privatsphäre), alle Schlüssel mit Vorgabe und Zeile in den Einstellungen.
assert_eq "Weckwort ist aus" "false" "$(python3 -c 'import json,sys; print(str(json.load(open(sys.argv[1]))["assistent"]["weckwort"]).lower())' "$ROOT/orchard/standard.json")"
for k in weckwort weckwortName weckwortSenden weckwortEmpfindlichkeit; do
  assert_eq "Einstellung assistent.$k in Seiten.qml" "1" "$(grep -c "w: \"assistent.$k\"" "$ROOT/orchard/module/einstellungen/Seiten.qml")"
done
assert_eq "Hinweis zum Mikrofon" "1" "$(grep -c 'ist das Mikrofon offen' "$ROOT/orchard/apps/assistent/WeckwortEinstellung.qml")"
# Einbau: Ki schaltet den Dienst, Assistent nimmt „zuhoeren“, Chat hat das Mikrofon.
assert_eq "Ki schaltet den Dienst" "1" "$(grep -c '"orchard-weckwort", "--schalte"' "$ROOT/orchard/dienste/Ki.qml")"
assert_eq "IPC zuhoeren" "1" "$(grep -c 'function zuhoeren(): void' "$ROOT/orchard/dienste/Ki.qml")"
assert_eq "Assistent nimmt zuhoeren" "1" "$(grep -c 'text === "zuhoeren"' "$ROOT/orchard/assistent.qml")"
assert_eq "Chat hört zu" "1" "$(grep -c 'Zuhoeren {' "$ROOT/orchard/apps/assistent/Chat.qml")"
assert_eq "Zuhören über den Helfer" "1" "$(grep -c '"orchard-weckwort", "hoere"' "$ROOT/orchard/apps/assistent/Zuhoeren.qml")"
# Deinstallation räumt auf, Nennung der Quelle, kein fremder Name in der Oberfläche.
assert_eq "Deinstallation schaltet ab" "1" "$(grep -c 'orchard-weckwort.service' "$ROOT/uninstall.sh")"
assert_eq "Deinstallation löscht das Modell" "1" "$(grep -c '.local/share/orchard/weckwort' "$ROOT/uninstall.sh")"
assert_eq "Nennung in CREDITS.md" "1" "$(grep -c 'Vosk' "$ROOT/CREDITS.md")"
assert_eq "kein fremder Assistentenname" "" "$(grep -rli 'siri' "$ROOT/orchard" "$ROOT/bin/orchard-weckwort" || true)"
assert_eq "Modell nicht im Repo" "" "$(find "$ROOT" -name 'vosk-model*' -not -path '*/.git/*' | head -1)"
finish
