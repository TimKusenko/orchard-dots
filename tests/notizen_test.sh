#!/usr/bin/env bash
# Prüft bin/orchard-notizen in Temp-Ordnern (Attrappen statt echter Paketverwaltung, kein Netz).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
assert_eq "orchard-notizen ist ausführbar" "ja" "$([ -x "$ROOT/bin/orchard-notizen" ] && echo ja)"
aus="$(python3 "$ROOT/tests/notizen_test.py" 2>&1)"
code=$?
assert_eq "notizen_test.py" "0" "$code"
if [ "$code" = 0 ]; then printf '%s\n' "$aus" | grep '^Ran '; else printf '%s\n' "$aus" | tail -60; fi
if command -v node >/dev/null 2>&1; then
  TMP="$(mktemp -d)"
  { sed '/^\.pragma/d' "$ROOT/orchard/apps/notizen/Schreiben.js"; cat "$ROOT/tests/notizen_schreiben_test.js"; } >"$TMP/t.js"
  assert_eq "Schreiben: Titel aus erster Zeile, Verweise, Vorschau" "gut" "$(node "$TMP/t.js" 2>&1)"
  { sed '/^\.pragma/d' "$ROOT/orchard/apps/notizen/Editor.js"; cat "$ROOT/tests/notizen_editor_test.js"; } >"$TMP/e.js"
  assert_eq "Editor: Formatierung ohne Zeichenverlust, Cursor, Rückgängig, Befehle" "gut" "$(node "$TMP/e.js" 2>&1)"
  { sed '/^\.pragma/d' "$ROOT/orchard/apps/notizen/Kopf.js"; cat "$ROOT/tests/notizen_kopf_test.js"; } >"$TMP/k.js"
  assert_eq "Kopfdaten: Symbol, Titelbild, Eigenschaften lesen und setzen" "gut" "$(node "$TMP/k.js" 2>&1)"
  rm -rf "$TMP"
else
  echo "Hinweis: node fehlt – Schreiben.js und Editor.js übersprungen"
fi
finish
