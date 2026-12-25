#!/usr/bin/env bash
# Prüft Bluetooth: Namen, Typ, Akku (bin/orchard-system) und dass alle Ansichten lesbare Namen zeigen.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
aus="$(PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/bluetooth_test.py" "$ROOT" "$TMP" 2>&1)"
assert_eq "Bluetooth-Helfer" "0" "$?"
printf '%s\n' "$aus"

# Kein rohes g.name mehr in den Ansichten: überall Netz.btName (Alias > Name > Modell > Typ + Adresse).
for f in orchard/module/schnellzugriff/SeiteBluetooth.qml orchard/module/einstellungen/Bluetooth.qml orchard/module/karten/KarteBluetooth.qml orchard/module/leiste/info/InfoBluetooth.qml orchard/module/leiste/teile/TeilBluetooth.qml orchard/module/schnellzugriff/Katalog.qml; do
  assert_eq "$f zeigt lesbare Namen" "" "$(grep -nE '(modelData|\bg|verbunden\[0\]\??|btVerbunden\[0\]\??)\.name\b' "$ROOT/$f" | grep -v 'btName' || true)"
  assert_eq "$f benutzt btName" "ja" "$(grep -q 'Netz.btName' "$ROOT/$f" && echo ja)"
done
N="$ROOT/orchard/dienste/Netz.qml"
for fn in btName btTyp btAkku btUmbenennen btBenannt; do
  assert_eq "Netz.$fn" "1" "$(grep -c "function $fn(" "$N")"
done
# Bekannte und gefundene getrennt, Umbenennen und Vergessen an beiden Stellen.
for f in orchard/module/schnellzugriff/SeiteBluetooth.qml orchard/module/einstellungen/Bluetooth.qml; do
  assert_eq "$f trennt Meine Geräte" "1" "$(grep -c '"Meine Geräte"' "$ROOT/$f")"
  assert_eq "$f trennt Geräte in der Nähe" "1" "$(grep -c '"Geräte in der Nähe"' "$ROOT/$f")"
  assert_eq "$f kann umbenennen" "1" "$(grep -c 'Netz.btUmbenennen' "$ROOT/$f")"
  assert_eq "$f kann vergessen" "1" "$(grep -c 'forget()' "$ROOT/$f")"
done
# bluetoothctl nur bei Bedarf, nie im Takt: der Takt ist ein einmaliger Sammler.
assert_eq "kein Dauer-Takt für bluetoothctl" "0" "$(awk '/id: _btTakt/,/}/' "$N" | grep -c 'repeat: true')"
finish
