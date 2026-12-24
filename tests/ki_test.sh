#!/usr/bin/env bash
# Prüft den Helfer des Assistenten gegen Attrappen auf 127.0.0.1, ohne Netz und ohne echte Programme.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
aus="$(PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/ki_test.py" "$ROOT" "$TMP" 2>&1)"
assert_eq "Helfer des Assistenten" "0" "$?"
printf '%s\n' "$aus"
aus="$(PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/ki_waechter_test.py" "$ROOT" "$TMP" 2>&1)"
assert_eq "Wächter des Assistenten" "0" "$?"
printf '%s\n' "$aus"

# Darstellung der Antworten: nie rohes HTML, keine Bilder, Verweise nur mit http(s).
if command -v node >/dev/null 2>&1; then
  { sed '/^\.pragma/d' "$ROOT/orchard/apps/assistent/markdown.js"; cat "$ROOT/tests/ki_test.js"; } >"$TMP/md.js"
  assert_eq "Markdown ist sicher" "gut" "$(node "$TMP/md.js" 2>&1)"
else
  echo "Hinweis: node fehlt – Markdown-Prüfung übersprungen"
fi
finish
