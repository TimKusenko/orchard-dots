#!/usr/bin/env bash
# Prüft die Kamera-App: Einbindung, Einstellungen, Filter.js, Shader und bin/orchard-kamera.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
cd "$ROOT" || exit 1
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
ja() { "$@" >/dev/null 2>&1 && echo ja || echo nein; }

for f in orchard/kamera.qml orchard/apps/kamera/Kamera.qml orchard/apps/kamera/Filter.js bin/orchard-kamera \
  orchard/apps/kamera/Taste.qml orchard/apps/kamera/Countdown.qml orchard/apps/kamera/Streifen.qml \
  menue/orchard-kamera.desktop menue/symbole/orchard-kamera.svg orchard/bilder/einstellungen/kamera.svg \
  orchard/shader/kamera.frag orchard/shader/kamera.frag.qsb; do
  assert_file "$f"
done
assert_eq "Shader übersetzt" "ja" "$(ja test ! orchard/shader/kamera.frag -nt orchard/shader/kamera.frag.qsb)"
assert_eq "orchard-kamera ausführbar" "ja" "$(ja test -x bin/orchard-kamera)"
assert_eq "orchard-app kennt kamera" "ja" "$(ja grep -q '| kamera[ )|]' bin/orchard-app)"
assert_eq "Menüleiste kennt kamera" "ja" "$(ja grep -q '"kamera"[],]' orchard/module/leiste/teile/TeilAppmenue.qml)"
for w in aufloesung spiegeln selbstausloeser ton raster klang modus serie helligkeit streifen; do
  assert_eq "Vorgabe kamera.$w" "ja" "$(ja python3 -c 'import json,sys; json.load(open("orchard/standard.json"))["kamera"][sys.argv[1]]' "$w")"
  assert_eq "Zeile kamera.$w" "1" "$(grep -c "w: \"kamera.$w\"" orchard/module/einstellungen/Seiten.qml)"
done

# Oberfläche: Typo-Skala statt eigener Schriftgrößen, Leerzustand aus dem gemeinsamen Baustein
K=orchard/apps/kamera
assert_eq "kein rohes Text {} in der Kamera" "" "$(grep -nE '^\s*Text \{' $K/*.qml || true)"
assert_eq "keine eigenen Schriftgrößen aus Optik" "" "$(grep -nE 'font\.pixelSize: *Optik\.' $K/*.qml || true)"
assert_eq "Leerzustand über Leer" "1" "$(grep -c '^        Leer {' $K/Kamera.qml)"
# Sparsam: Filter-Vorschau und Galerie nur geladen, wenn offen; Timer laufen nur bei Bedarf
assert_eq "Band über einen Loader" "ja" "$(ja grep -q 'active: wurzel.bereit && (wurzel.klappe === "streifen"' $K/Kamera.qml)"
assert_eq "kein Timer läuft von selbst" "" "$(grep -A4 -E '^\s*Timer \{' $K/*.qml | grep -E 'running: true|repeat: true.*running' || true)"
assert_eq "keine Dauer-Animation ohne Bedingung" "" "$(grep -n 'loops: Animation.Infinite' -B2 $K/*.qml | grep -E 'running: (true|1)' || true)"
# Jeder Menüpunkt der Kamera hat eine Behandlung
for id in $(grep -oE '\{ id: "[a-z.]+"' orchard/kamera.qml | sed 's/{ id: "//;s/"//' | grep -vE '^(ablage|darstellung)$'); do
  case "$id" in modus.*) id=modus. ;; esac
  assert_eq "Menüpunkt $id behandelt" "ja" "$(ja grep -qE "id( ===|\.startsWith\() ?\"$id" orchard/kamera.qml)"
done
# Tastenkürzel aus den Hinweisen gibt es auch wirklich
for k in F S V T M G L H P; do
  assert_eq "Kürzel $k" "1" "$(grep -c "sequence: \"$k\"" $K/Kamera.qml)"
done

if command -v node >/dev/null 2>&1; then
  sed 's/^\.pragma library//' orchard/apps/kamera/Filter.js >"$T/f.js"
  cat >>"$T/f.js" <<'JS'
const an = (m, rgb) => m.map(z => z[0] * rgb[0] + z[1] * rgb[1] + z[2] * rgb[2] + z[3]);
const nah = (a, b) => a.every((x, i) => Math.abs(x - b[i]) < 1e-6);
const f = [
  [werte("keiner").join(), "1,0,0,0,0,1,0,0,0,0,1,0,0,0,0,1"],
  [werte("gibtsnicht").join(), werte("keiner").join()],
  [werte("sepia").length, 16],
  // Schwarzweiß: alle drei Kanäle gleich
  [(() => { const r = an(finde("sw").m, [0.9, 0.2, 0.1]); return Math.abs(r[0] - r[1]) < 1e-9 && Math.abs(r[1] - r[2]) < 1e-9; })(), true],
  // Grau bleibt bei Lebhaft grau (nur Sättigung und Kontrast um die Mitte)
  [nah(an(finde("lebhaft").m, [0.5, 0.5, 0.5]), [0.5, 0.5, 0.5]), true],
  [liste.map(x => x.id).join(), "keiner,lebhaft,warm,kuehl,drama,verblasst,sw,sepia"]
];
const i = f.findIndex(([ist, soll]) => ist !== soll);
console.log(i < 0 ? "gut" : "Fall " + i + ": " + JSON.stringify(f[i][0]));
JS
  assert_eq "Filter.js rechnet richtig" "gut" "$(node "$T/f.js" 2>&1)"
else
  echo "Hinweis: node fehlt – Filter.js übersprungen"
fi

H="$T/heim"
mkdir -p "$H"
ok() { env HOME="$H" XDG_CACHE_HOME="$H/.cache" XDG_CONFIG_HOME="$H/.config" ORCHARD_LANG=de bash bin/orchard-kamera "$@"; }
assert_eq "ordner foto: Bilder/Kamera" "$H/Bilder/Kamera" "$(ok ordner foto)"
assert_eq "ordner video: Videos/Kamera" "$H/Videos/Kamera" "$(ok ordner video)"
assert_eq "ordner angelegt" "ja" "$(ja test -d "$H/Videos/Kamera")"
assert_eq "letzte: leer ohne Aufnahmen" "" "$(ok letzte)"
: >"$H/Bilder/Kamera/Foto 1.jpg"
sleep 1
: >"$H/Videos/Kamera/Video 2.mp4"
assert_eq "letzte: die neueste" "$H/Videos/Kamera/Video 2.mp4" "$(ok letzte)"
ok quatsch >/dev/null 2>&1
assert_eq "unbekannter Befehl: Exit 64" "64" "$?"

# liste: neueste zuerst, Anzahl begrenzt, Unsinn abgewiesen
sleep 1
: >"$H/Bilder/Kamera/Foto 3.jpg"
: >"$H/Bilder/Kamera/fremd.png"
assert_eq "liste: neueste zuerst" "$H/Bilder/Kamera/Foto 3.jpg|$H/Videos/Kamera/Video 2.mp4|$H/Bilder/Kamera/Foto 1.jpg" "$(ok liste | paste -sd '|' -)"
assert_eq "liste 2: nur zwei" "2" "$(ok liste 2 | wc -l | tr -d ' ')"
ok liste abc >/dev/null 2>&1
assert_eq "liste abc: Exit 64" "64" "$?"
ok liste 0 >/dev/null 2>&1
assert_eq "liste 0: Exit 64" "64" "$?"

# papierkorb: nur Aufnahmen aus den Kamera-Ordnern, über orchard-dateien (hier eine Attrappe)
mkdir -p "$T/bin" "$T/tonne"
cat >"$T/bin/orchard-dateien" <<'PY'
#!/usr/bin/env python3
import json, os, shutil, sys
a = json.load(sys.stdin)
for p in a["pfade"]:
    shutil.move(p, os.path.join(os.environ["TONNE"], os.path.basename(p)))
PY
chmod +x "$T/bin/orchard-dateien"
pk() { env PATH="$T/bin:$PATH" TONNE="$T/tonne" HOME="$H" XDG_CACHE_HOME="$H/.cache" XDG_CONFIG_HOME="$H/.config" bash bin/orchard-kamera papierkorb "$@"; }
pk "$H/Bilder/Kamera/Foto 3.jpg" >/dev/null 2>&1
assert_eq "papierkorb: Foto weg" "0|nein|ja" "$?|$(ja test -e "$H/Bilder/Kamera/Foto 3.jpg")|$(ja test -e "$T/tonne/Foto 3.jpg")"
pk "$H/Bilder/Kamera/fremd.png" >/dev/null 2>&1
assert_eq "papierkorb: fremde Endung abgewiesen" "65|ja" "$?|$(ja test -e "$H/Bilder/Kamera/fremd.png")"
: >"$H/Bilder/Kamera/falsch.mp4"
pk "$H/Bilder/Kamera/falsch.mp4" >/dev/null 2>&1
assert_eq "papierkorb: Video im Bilderordner abgewiesen" "65" "$?"
: >"$H/anders.jpg"
pk "$H/anders.jpg" >/dev/null 2>&1
assert_eq "papierkorb: außerhalb abgewiesen" "65|ja" "$?|$(ja test -e "$H/anders.jpg")"
ln -s "$H/anders.jpg" "$H/Bilder/Kamera/link.jpg"
pk "$H/Bilder/Kamera/link.jpg" >/dev/null 2>&1
assert_eq "papierkorb: Verknüpfung nach außen abgewiesen" "65|ja" "$?|$(ja test -e "$H/anders.jpg")"
pk "$H/Bilder/Kamera/gibtsnicht.jpg" >/dev/null 2>&1
assert_eq "papierkorb: fehlende Datei Exit 1" "1" "$?"
if command -v ffmpeg >/dev/null 2>&1; then
  p="$(ok testbild)"
  assert_eq "testbild: Datei im Zwischenspeicher" "$H/.cache/orchard/kamera-testbild.mp4" "$p"
  assert_eq "testbild: nicht leer" "ja" "$(ja test -s "$p")"
else
  echo "Hinweis: ffmpeg fehlt – Testbild übersprungen"
fi
finish
