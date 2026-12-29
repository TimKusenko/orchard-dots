#!/usr/bin/env bash
# Prüft die Video-App: Einbindung, Einstellungen, zeit.js und bin/orchard-video (nur Dateien, kein Netz).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
cd "$ROOT" || exit 1
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
ja() { "$@" >/dev/null 2>&1 && echo ja || echo nein; }

# --- Einbindung ---
for f in orchard/video.qml orchard/apps/video/Video.qml orchard/apps/video/Spieler.qml orchard/apps/video/BildImBild.qml \
  orchard/apps/video/Zeitleiste.qml orchard/apps/video/InfoTafel.qml orchard/apps/video/Tastenhilfe.qml \
  orchard/apps/video/zeit.js bin/orchard-video menue/orchard-video.desktop menue/symbole/orchard-video.svg \
  orchard/bilder/einstellungen/video.svg; do
  assert_file "$f"
done
assert_eq "orchard-video ausführbar" "ja" "$(ja test -x bin/orchard-video)"
assert_eq "orchard-app kennt video" "ja" "$(ja grep -q '| video |' bin/orchard-app)"
assert_eq "Menüleiste kennt video" "ja" "$(ja grep -q '"video"' orchard/module/leiste/teile/TeilAppmenue.qml)"
assert_eq "AppId orchard-video" "ja" "$(ja grep -q 'pragma AppId orchard-video' orchard/video.qml)"
assert_eq "Standard-App für Videos (MimeType)" "ja" "$(ja grep -q '^MimeType=video/mp4;' menue/orchard-video.desktop)"
assert_eq "Installer setzt Video als Standard" "ja" "$(ja grep -q 'xdg-mime default orchard-video.desktop' install.sh)"
assert_eq "qt6-multimedia im Paketliste" "ja" "$(ja grep -q '^qt6-multimedia ' packages/pacman.txt)"
assert_eq "qt6-multimedia-ffmpeg in der Paketliste" "ja" "$(ja grep -q '^qt6-multimedia-ffmpeg ' packages/pacman.txt)"
assert_eq "Bild im Bild heißt wie die Hyprland-Regel" "ja" "$(ja grep -q '"Bild im Bild", "Picture in picture"' orchard/apps/video/BildImBild.qml)"
assert_eq "Hyprland-Regel für Bild im Bild" "ja" "$(ja grep -q 'Bild.im.Bild' hypr/hyprland.lua)"
assert_eq "orchard-app setzt Hardware-Dekodierung für Video" "ja" "$(ja grep -q 'orchard-video hwtyp' bin/orchard-app)"
assert_eq "VA-API-Treiber für Intel in der Paketliste" "ja" "$(ja grep -q '^intel-media-driver ' packages/pacman.txt)"
assert_eq "vainfo in der Paketliste" "ja" "$(ja grep -q '^libva-utils ' packages/pacman.txt)"
assert_eq "Typo-Skala statt fester Größen" "" "$(grep -n 'groesse: Optik\.\|pixelSize: Optik.gross +' orchard/apps/video/*.qml || true)"
assert_eq "Tafeln nur bei Bedarf geladen" "2" "$(grep -c 'active: spieler.infoOffen\|active: spieler.hilfeOffen' orchard/apps/video/Spieler.qml)"
assert_eq "Zeitleisten-Bild wird verschoben, nicht neu geladen" "nein" "$(ja grep -q 'sourceClipRect' orchard/apps/video/Zeitleiste.qml)"
assert_eq "Tastenübersicht kennt Kapitel und Bildschritt" "ja" "$(ja grep -q 'Ein Bild zurück / vor' orchard/apps/video/Tastenhilfe.qml)"
assert_eq "keine Klartext-Pfade" "" "$(grep -rn '/Users/\|/home/' orchard/apps/video orchard/video.qml bin/orchard-video || true)"

# --- Einstellungen: Vorgabe und Zeile ---
std() { python3 -c 'import json,sys; d=json.load(open("orchard/standard.json")); print(d["video"][sys.argv[1]])' "$1"; }
for w in ordner fortsetzen weiter lautstaerke sprung untertitel untertitelSprache untertitelGroesse untertitelStil untertitelVersatz tonSprache streamHoehe hardware leistenBilder kapitel startKarte naechsteFolge; do
  assert_eq "Vorgabe video.$w" "ja" "$(ja std "$w")"
done
for w in ordner fortsetzen weiter sprung untertitel untertitelSprache untertitelGroesse untertitelStil untertitelVersatz tonSprache streamHoehe hardware leistenBilder kapitel startKarte naechsteFolge; do
  assert_eq "Zeile video.$w" "1" "$(grep -c "w: \"video.$w\"" orchard/module/einstellungen/Seiten.qml)"
done
assert_eq "Seite video in Programme" "ja" "$(ja grep -q 'video: \["apps"' orchard/module/einstellungen/Seiten.qml)"

# --- zeit.js ---
if command -v node >/dev/null 2>&1; then
  sed 's/^\.pragma library//' orchard/apps/video/zeit.js >"$T/zeit.js"
  cat >>"$T/zeit.js" <<'JS'
const c = [[1000, 3000, "a"], [2000, 4000, "b"], [5000, 6000, "c"]];
const k = [[1000, "Vorspann"], [20000, "Teil"], [60000, "Abspann"]];
const alle = [{ p: "a", o: "S", n: "A" }, { p: "b", o: "S", n: "B" }, { p: "c", o: "S", n: "C" }, { p: "x", o: "", n: "X" }];
const ix = { a: 0, b: 1, c: 2, x: 3 };
const g = { a: { pos: 600000, dauer: 600000, zeit: 5, fertig: true }, x: { pos: 120000, dauer: 600000, zeit: 3 } };
const f = [
  [dauer(75000), "1:15"], [dauer(3725000), "1:02:05"], [dauer(0), "0:00"],
  [lang(2820000, true), "47 Min."], [lang(5520000, false), "1 h 32 min"],
  [fortsetzen(20000, 600000), 0], [fortsetzen(120000, 600000), 120000], [fortsetzen(590000, 600000), 0],
  [untertitelBei(c, 500), ""], [untertitelBei(c, 2500), "a<br>b"], [untertitelBei(c, 3500), "b"], [untertitelBei(c, 5500), "c"], [untertitelBei([], 1), ""],
  [naechstes([{ p: "a", o: "S" }, { p: "b", o: "S" }, { p: "c", o: "X" }], "a").p, "b"],
  [naechstes([{ p: "a", o: "S" }, { p: "b", o: "S" }, { p: "c", o: "X" }], "b"), null],
  [["Folge 10", "Folge 2"].sort(vergleiche).join(), "Folge 2,Folge 10"],
  // Längen: unter 10 Minuten mit Sekunden, volle Stunden ohne „0 Min.“
  [lang(90000, true), "1 Min. 30 s"], [lang(120000, true), "2 Min."], [lang(3600000, true), "1 Std."], [lang(3599000, false), "1 h"],
  // Abspann nie länger als ein Zehntel: ein 90-s-Video bei 0:41 geht weiter
  [fortsetzen(41000, 90020), 41000], [fortsetzen(85000, 90000), 0],
  // Kapitel
  [kapitelBei(k, 500), -1], [kapitelBei(k, 1000), 0], [kapitelBei(k, 25000), 1], [kapitelBei(k, 99000), 2], [kapitelBei([], 5), -1],
  [kapitelZiel(k, 25000, 1), 60000], [kapitelZiel(k, 61000, 1), -1], [kapitelZiel(k, 25000, -1), 20000], [kapitelZiel(k, 21000, -1), 1000],
  // Zeitleisten-Kacheln und Bildschritt
  [kachelBei(0, 100000, 100), 0], [kachelBei(50500, 100000, 100), 50], [kachelBei(100000, 100000, 100), 99], [kachelBei(5, 0, 100), 0],
  [bildDauer(25), 40], [bildDauer(50), 20], [bildDauer(0), 40],
  // Gesehen, Weiterschauen mit nächster Folge, Ordner mit Stand
  [gesehen({ pos: 600000, dauer: 600000, fertig: true }), true], [gesehen({ pos: 590000, dauer: 600000 }), true], [gesehen({ pos: 120000, dauer: 600000 }), false], [gesehen(null), false],
  [weiterschauen(g, alle, ix, true, 20).map(e => e.p + (e.naechste ? "*" : "")).join(), "b*,x"],
  [weiterschauen(g, alle, ix, false, 20).map(e => e.p).join(), "x"],
  [weiterschauen(Object.assign({ b: { pos: 50000, dauer: 600000, zeit: 9 } }, g), alle, ix, true, 20).map(e => e.p + (e.naechste ? "*" : "")).join(), "b,x"],
  [ordnerMitStand(alle, g, "V").map(o => o.n + o.gesehen + "/" + o.anzahl).join(), "V0/1,S1/3"]
];
const i = f.findIndex(([ist, soll]) => ist !== soll);
console.log(i < 0 ? "gut" : "Fall " + i + ": " + JSON.stringify(f[i][0]));
JS
  assert_eq "zeit.js rechnet richtig" "gut" "$(node "$T/zeit.js" 2>&1)"
else
  echo "Hinweis: node fehlt – zeit.js übersprungen"
fi

# --- orchard-video ---
H="$T/heim"
mkdir -p "$H/Videos/Serie/Subs" "$H/Videos/.versteckt"
: >"$H/Videos/Serie/Meine.Serie.S01E10.mkv"
: >"$H/Videos/Serie/Meine.Serie.S01E02.mkv"
: >"$H/Videos/Film.mp4"
: >"$H/Videos/notiz.txt"
: >"$H/Videos/.versteckt/geheim.mp4"
printf '\xef\xbb\xbf1\r\n00:00:01,000 --> 00:00:02,500\r\n<i>Hallo</i> & <script>x</script>\r\n\r\n2\r\n00:00:03,000 --> 00:00:04,000\r\nZwei\r\nZeilen\r\n' >"$H/Videos/Serie/Meine.Serie.S01E02.de.srt"
printf 'WEBVTT\n\n00:01.000 --> 00:02.000\nKurz\n' >"$H/Videos/Serie/Subs/Englisch.vtt"
printf '1\n00:00:01,000 --> 00:00:02,000\nGr\xfc\xdfe\n' >"$H/Videos/Film.srt"
ov() { env HOME="$H" XDG_CACHE_HOME="$H/.cache" XDG_CONFIG_HOME="$H/.config" ORCHARD_LANG=de python3 bin/orchard-video "$@"; }
py() { python3 -c "import json,sys; z=[json.loads(l) for l in sys.stdin if l.strip()]; $1"; }

aus="$(echo "{\"ordner\": \"$H/Videos\"}" | ov liste -)"
assert_eq "liste: nur Videos, ohne Verstecktes" "Film|Meine Serie S01E02|Meine Serie S01E10" \
  "$(printf '%s\n' "$aus" | py 'print("|".join(e["n"] for x in z for e in x.get("teil", [])))')"
assert_eq "liste: Unterordner als o" ",Serie,Serie" "$(printf '%s\n' "$aus" | py 'print(",".join(e["o"] for x in z for e in x.get("teil", [])))')"
assert_eq "liste: endet mit fertig" "True" "$(printf '%s\n' "$aus" | py 'print(z[-1].get("fertig"))')"
aus="$(echo "{\"ordner\": \"$H/Videos\", \"flach\": true}" | ov liste -)"
assert_eq "liste flach: ohne Unterordner" "Film" "$(printf '%s\n' "$aus" | py 'print("|".join(e["n"] for x in z for e in x.get("teil", [])))')"
aus="$(echo "{\"ordner\": \"$H/gibtsnicht\"}" | ov liste -)"
assert_eq "liste: fehlender Ordner" "True" "$(printf '%s\n' "$aus" | py 'print(z[-1].get("fehlt"))')"

aus="$(echo "{\"pfad\": \"$H/Videos/Serie/Meine.Serie.S01E02.mkv\"}" | ov info -)"
assert_eq "info: Untertitel daneben und im Ordner Subs" "Deutsch|Englisch" \
  "$(printf '%s\n' "$aus" | py 'print("|".join(e["sprache"] or e["titel"] for e in z[0]["extern"]))')"
aus="$(echo "{\"datei\": \"$H/Videos/Serie/Meine.Serie.S01E02.de.srt\"}" | ov untertitel -)"
assert_eq "untertitel: SRT mit BOM, CRLF, nur sichere Tags" \
  '[[1000, 2500, "<i>Hallo</i> &amp; &lt;script&gt;x&lt;/script&gt;"], [3000, 4000, "Zwei<br>Zeilen"]]' \
  "$(printf '%s\n' "$aus" | py 'print(json.dumps(z[0]["cues"], ensure_ascii=False))')"
aus="$(echo "{\"datei\": \"$H/Videos/Serie/Subs/Englisch.vtt\"}" | ov untertitel -)"
assert_eq "untertitel: WebVTT ohne Stunden" '[[1000, 2000, "Kurz"]]' "$(printf '%s\n' "$aus" | py 'print(json.dumps(z[0]["cues"]))')"
aus="$(echo "{\"datei\": \"$H/Videos/Film.srt\"}" | ov untertitel -)"
assert_eq "untertitel: Windows-1252" "Grüße" "$(printf '%s\n' "$aus" | py 'print(z[0]["cues"][0][2])')"

aus="$(echo '{"url": "https://example.org/pfad/Ein.Film.mp4?x=1"}' | ov stream -)"
assert_eq "stream: direkte Datei ohne yt-dlp" "Ein Film|https://example.org/pfad/Ein.Film.mp4?x=1" \
  "$(printf '%s\n' "$aus" | py 'print(z[0]["titel"] + "|" + z[0]["url"])')"
aus="$(echo '{"url": "file:///etc/passwd"}' | ov stream -)"
assert_eq "stream: nur Netzadressen" "1" "$(printf '%s\n' "$aus" | py 'print(int("fehler" in z[0]))')"
echo '{"url": "kein"}' | ov stream - >/dev/null
assert_eq "stream: Fehler mit Exit 1" "1" "$?"
echo 'kaputt' | ov liste - >/dev/null
assert_eq "kein JSON: Exit 2" "2" "$?"

# Hardware-Dekodierung: Einstellung entscheidet, was orchard-app an Qt weitergibt
assert_eq "hwtyp: Vorgabe VA-API zuerst" "vaapi,vdpau,cuda" "$(ov hwtyp)"
mkdir -p "$H/.config/orchard"
echo '{"video": {"hardware": "aus"}}' >"$H/.config/orchard/einstellungen.json"
assert_eq "hwtyp: aus = nur Prozessor" "none" "$(ov hwtyp)"
assert_eq "hardware: meldet aus mit Hinweis" "False|True" "$(ov hardware - </dev/null | py 'print(str(z[0]["an"]) + "|" + str(z[0]["hinweis"] != ""))')"
rm -f "$H/.config/orchard/einstellungen.json"
assert_eq "hardware: Felder vollständig" "an,formate,geraet,hinweis,nutzbar,treiber" "$(ov hardware - </dev/null | py 'print(",".join(sorted(z[0])))')"
assert_eq "vainfo: Formate aus der Ausgabe" "H.264|H.265|VP9|AV1" "$(python3 -c '
import importlib.machinery as m, importlib.util as u
l = m.SourceFileLoader("ov", "bin/orchard-video"); o = u.module_from_spec(u.spec_from_loader("ov", l)); l.exec_module(o)
t = "VAProfileH264Main : VAEntrypointVLD\nVAProfileH264High : VAEntrypointEncSlice\nVAProfileHEVCMain10 : VAEntrypointVLD\nVAProfileVP9Profile0 : VAEntrypointVLD\nVAProfileAV1Profile0 : VAEntrypointVLD\nVAProfileJPEGBaseline : VAEntrypointVLD\n"
print("|".join(o.va_formate(t)))')"
echo '{"pfad": "/gibt/es/nicht.mp4"}' | ov leiste - >/dev/null
assert_eq "leiste: fehlende Datei = Exit 1" "1" "$?"

# Mit ffmpeg: Länge, Bildmaße und Vorschaubild eines echten (winzigen) Videos
if command -v ffmpeg >/dev/null 2>&1 && command -v ffprobe >/dev/null 2>&1; then
  ffmpeg -nostdin -v error -y -f lavfi -i "testsrc=size=160x90:rate=10" -t 3 -pix_fmt yuv420p "$H/Videos/Echt.mp4"
  aus="$(echo "[\"$H/Videos/Echt.mp4\"]" | ov vorschau -)"
  assert_eq "vorschau: Länge und Maße" "3000 160x90" "$(printf '%s\n' "$aus" | py 'print(z[0]["d"], "%dx%d" % (z[0]["b"], z[0]["h"]))')"
  assert_eq "vorschau: Bild im Zwischenspeicher" "ja" "$(ja test -s "$(printf '%s\n' "$aus" | py 'print(z[0]["v"])')")"
  # Kapitel und Technik aus der Datei
  printf ';FFMETADATA1\n[CHAPTER]\nTIMEBASE=1/1000\nSTART=0\nEND=4000\ntitle=Anfang\n[CHAPTER]\nTIMEBASE=1/1000\nSTART=4000\nEND=8000\n' >"$T/kap.txt"
  ffmpeg -nostdin -v error -y -f lavfi -i "testsrc=size=160x90:rate=10" -i "$T/kap.txt" -map 0 -map_chapters 1 -t 8 -pix_fmt yuv420p "$H/Videos/Kapitel.mp4"
  aus="$(echo "{\"pfad\": \"$H/Videos/Kapitel.mp4\"}" | ov info -)"
  assert_eq "info: Kapitel mit Titel und Ersatzname" '[[0, "Anfang"], [4000, "Kapitel 2"]]' "$(printf '%s\n' "$aus" | py 'print(json.dumps(z[0]["kapitel"], ensure_ascii=False))')"
  assert_eq "info: Technik (Format, Bildrate)" "h264 10" "$(printf '%s\n' "$aus" | py 'print(z[0]["technik"]["vcodec"], int(z[0]["technik"]["fps"]))')"
  # Zeitleisten-Bilder: 10×10 Kacheln zu 128×72, beim zweiten Mal aus dem Zwischenspeicher
  aus="$(echo "{\"pfad\": \"$H/Videos/Kapitel.mp4\"}" | ov leiste -)"
  bild="$(printf '%s\n' "$aus" | py 'print(z[0]["leiste"])')"
  assert_eq "leiste: Bild 1280×720" "1280x720" "$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=s=x:p=0 "$bild")"
  assert_eq "leiste: Raster in der Antwort" "10 10 128 72" "$(printf '%s\n' "$aus" | py 'print(z[0]["spalten"], z[0]["zeilen"], z[0]["b"], z[0]["h"])')"
  vorher="$(stat -c %Y "$bild" 2>/dev/null || stat -f %m "$bild")"
  sleep 1
  echo "{\"pfad\": \"$H/Videos/Kapitel.mp4\"}" | ov leiste - >/dev/null
  assert_eq "leiste: zweites Mal aus dem Zwischenspeicher" "$vorher" "$(stat -c %Y "$bild" 2>/dev/null || stat -f %m "$bild")"
  # Langer Weg (gezielte Sprünge) – hier mit vorgegebener Länge erzwungen, Ziel ist dasselbe Raster
  rm -f "$bild"
  echo "{\"pfad\": \"$H/Videos/Kapitel.mp4\", \"dauer\": 700000}" | ov leiste - >/dev/null
  assert_eq "leiste: langer Weg ergibt dasselbe Raster" "1280x720" "$(ffprobe -v error -select_streams v:0 -show_entries stream=width,height -of csv=s=x:p=0 "$bild")"
  aus="$(echo "{\"ordner\": \"$H/Videos\"}" | ov liste -)"
  assert_eq "liste: kennt danach die Länge" "3000" "$(printf '%s\n' "$aus" | py 'print([e for x in z for e in x.get("teil", []) if e["n"] == "Echt"][0]["d"])')"
else
  echo "Hinweis: ffmpeg fehlt – Vorschaubilder übersprungen"
fi
finish
