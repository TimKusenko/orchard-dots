#!/usr/bin/env bash
# Quickshell 0.3.2 liefert unter Hyprland 0.57 leere Monitore/Arbeitsflächen (focusedMonitor, monitorFor(…).activeWorkspace,
# focusedWorkspace, workspaces). Orchard rechnet Fokus, aktive Fläche und Vollbild selbst aus hyprctl (Hypr.qml + belegt.js).
set -uo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$REPO/tests/lib.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

if command -v node >/dev/null 2>&1; then
  { sed '/^\.pragma/d' "$REPO/orchard/module/leiste/belegt.js"; cat <<'JS'; } >"$TMP/v.js"
const mon = (o) => Object.assign({ name: "Virtual-1", x: 0, y: 0, width: 1366, height: 768, scale: 1, transform: 0, focused: false, activeWorkspace: { id: 1, name: "1" }, specialWorkspace: { name: "" } }, o);
const w = (o) => Object.assign({ at: [0, 0], size: [1366, 768], floating: false, fullscreen: 0, mapped: true, hidden: false, workspace: { id: 1 } }, o);
const b = bildschirm(mon({}));
const f = [
  [vollbild([], b), false],
  [vollbild([w({})], b), false],
  [vollbild([w({ fullscreen: 2 })], b), true],                       // echtes Vollbild
  [vollbild([w({ fullscreen: 3 })], b), true],
  [vollbild([w({ fullscreen: 1 })], b), false],                      // nur maximiert: Leiste gleitet weg, bleibt aber holbar
  [vollbild([w({ fullscreen: 2, workspace: { id: 2 } })], b), false],// andere Arbeitsfläche
  [vollbild([w({ fullscreen: 2, hidden: true })], b), false],
  [vollbild({ length: 1, 0: w({ fullscreen: 2 }) }, b), true],      // QVariantList
  [vollbild([w({ fullscreen: 2 })], null), false],
  [fokus({ "Virtual-1": mon({}), "HDMI-A-1": mon({ name: "HDMI-A-1", focused: true }) }), "HDMI-A-1"],
  [fokus({ "Virtual-1": mon({}) }), ""],
  [fokus(null), ""]
];
const i = f.findIndex(([ist, soll]) => ist !== soll);
console.log(i < 0 ? "gut" : "Fall " + i + ": " + f[i][0]);
JS
  assert_eq "Vollbild und Fokus rechnen richtig" "gut" "$(node "$TMP/v.js" 2>&1)"
else
  echo "Hinweis: node fehlt – Rechnungen übersprungen"
fi

H="$REPO/orchard/dienste/Hypr.qml"
assert_eq "Hypr: Fokus aus der eigenen Abfrage, Quickshell nur Rückfall" "1" "$(grep -c 'fokusSchirm: Belegt.fokus(monitore) || (Hyprland.focusedMonitor?.name ?? "")' "$H")"
assert_eq "Hypr: Vollbild aus den Fensterangaben" "1" "$(grep -c 'return Belegt.vollbild(Hyprland.toplevels.values.map(t => t.lastIpcObject), b);' "$H")"
# Außer Hypr.qml liest niemand mehr die leeren Quickshell-Werte.
assert_eq "keine leeren Quickshell-Werte außerhalb von Hypr.qml" "" \
  "$(grep -rlE 'focusedMonitor|focusedWorkspace|monitorFor\(|activeWorkspace\?\.hasFullscreen' "$REPO/orchard" | grep -v 'dienste/Hypr.qml$')"
assert_eq "Flächen gehen auf dem Bildschirm mit dem Fokus auf" "1" "$(grep -c 'bildschirm = Hypr.fokusSchirm;' "$REPO/orchard/dienste/Flaechen.qml")"
assert_eq "Leiste und Ränder kennen das Vollbild" "1 1" \
  "$(grep -c 'vollbild: Hypr.vollbild(modelData.name)' "$REPO/orchard/module/leiste/Leiste.qml") $(grep -c 'vollbild: Hypr.vollbild(modelData.name)' "$REPO/orchard/module/raender/Raender.qml")"
assert_eq "Arbeitsflächen-Anzeige folgt der echten Fläche" "1" "$(grep -c 'Hypr.arbeitsflaeche(leiste.modelData.name)' "$REPO/orchard/module/leiste/teile/TeilArbeitsflaechen.qml")"
finish
