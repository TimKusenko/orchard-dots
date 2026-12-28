#!/usr/bin/env bash
# Prüft bin/orchard-verbinden: Server im Netz (gio), Suche (avahi), Cloud-Speicher (rclone). Nur Attrappen, eigenes HOME.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
TMP="$(mktemp -d)" || exit 1
[ -n "$TMP" ] && [ -d "$TMP" ] || exit 1
trap 'rm -rf "$TMP"' EXIT

assert_eq "orchard-verbinden ist ausführbar" "ja" "$([ -x "$ROOT/bin/orchard-verbinden" ] && echo ja || echo nein)"
assert_file "$ROOT/systemd/orchard-wolke@.service"
assert_eq "Cloud-Dienst startet den Helfer" "1" "$(grep -c '^ExecStart=%h/.local/bin/orchard-verbinden wolke-laufen %i$' "$ROOT/systemd/orchard-wolke@.service")"
# Neue Pakete stehen in der Paketliste (Arch extra).
for p in gvfs gvfs-smb gvfs-dnssd avahi rclone fuse3; do
  assert_eq "Paket $p in pacman.txt" "1" "$(grep -cE "^$p( |$)" "$ROOT/packages/pacman.txt")"
done
# Zugangsdaten nur über stdin: der Helfer nimmt sie nie als Argument.
assert_eq "Dateien ruft orchard-verbinden nur mit Auftrag über stdin" "" "$(grep -h '"orchard-verbinden"' "$ROOT"/orchard/apps/dateien/*.qml | grep -v '"orchard-verbinden", "[a-z-]*", "-"\]' || true)"
if aus="$(env -u XDG_DATA_HOME HOME="$TMP" ORCHARD_TEST_ORDNER="$TMP" ORCHARD_WARTE_CODE=15 ORCHARD_WARTE_BROWSER=15 ORCHARD_WARTE_EINBINDEN=1 \
  PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/verbinden_test.py" 2>&1)"; then
  PASSES=$((PASSES + $(printf '%s\n' "$aus" | sed -n 's/^Ran \([0-9]*\) test.*/\1/p')))
  printf '%s\n' "$aus" | tail -n 3
else
  FAILS=$((FAILS + 1))
  printf '%s\n' "$aus" | tail -n 80
fi
finish
