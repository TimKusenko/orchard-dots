#!/usr/bin/env bash
# Prüft App-Symbole (selbst gezeichnet, aktuell, sauberes SVG), den Symbolsatz und orchard-symbole (Symbol-Thema).
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
cd "$ROOT" || exit 1

T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

# --- App-Symbole: der Generator erzeugt genau das, was im Repo liegt ---
mkdir -p "$T/kopie"
cp -R dev menue docs "$T/kopie/"
python3 "$T/kopie/dev/symbole.py"
assert_eq "Symbole entsprechen dev/symbole.py" "" "$(diff -r menue/symbole "$T/kopie/menue/symbole")"
assert_eq "Logo unverändert" "" "$(diff -r docs/logo "$T/kopie/docs/logo")"

# Jedes Orchard-Programm hat ein eigenes Symbol, jede .desktop-Datei zeigt auf eines.
for n in dateien musik notizen fotos rechner monitor laden programme geschaeft infrastruktur assistent einstellungen terminal vorschau aufnahme passwoerter mail video kamera kalender uhr alltag; do
  assert_file "menue/symbole/orchard-$n.svg"
done
for d in menue/*.desktop menue/ersatz/kitty.desktop; do
  i="$(sed -n 's/^Icon=//p' "$d")"
  case "$i" in orchard*) assert_file "menue/symbole/$i.svg" ;; *) assert_eq "$d: eigenes Symbol" "orchard-…" "$i" ;; esac
done

# Sauberes SVG, das Qt und GTK gleich zeichnen: lesbar, 128er-Raster, keine Filter/Masken/Clips,
# keine eingebetteten Bilder oder Schriften (alles selbst gezeichnet), keine Verweise nach außen.
pruefe_svg() {
  python3 - "$@" <<'EOF'
import sys, xml.etree.ElementTree as ET
ns = "{http://www.w3.org/2000/svg}"
verboten = {"filter", "mask", "clipPath", "image", "text", "foreignObject", "use", "script", "style", "pattern"}
for f in sys.argv[1:]:
    w = ET.parse(f).getroot()
    if w.get("viewBox") != "0 0 128 128":
        print(f, "viewBox")
    for e in w.iter():
        t = e.tag.replace(ns, "")
        if t in verboten:
            print(f, t)
        for k, v in e.attrib.items():
            if "href" in k or "http" in v.replace("http://www.w3.org/2000/svg", ""):
                print(f, k)
    ids = [e.get("id") for e in w.iter() if e.get("id")]
    if len(ids) != len(set(ids)):
        print(f, "doppelte id")
EOF
}
assert_eq "SVG sauber" "" "$(pruefe_svg menue/symbole/*.svg)"
assert_eq "Symbole haben Verlauf und Tiefe" "$(ls menue/symbole/*.svg | wc -l | tr -d ' ')" "$(grep -l 'radialGradient' menue/symbole/*.svg | wc -l | tr -d ' ')"

# --- Symbolsatz: ein Baustein, eine Strichstärke, Stil aus den Einstellungen ---
assert_eq "nur Symbol.qml benutzt die Symbolschrift" "orchard/bausteine/Symbol.qml" "$(grep -rl 'Material Symbols' orchard --include='*.qml')"
assert_eq "keine eigene Strichstärke außerhalb von Symbol.qml" "" "$(grep -rln 'wght' orchard --include='*.qml' | grep -v 'bausteine/Symbol.qml' || true)"
for w in symbolStil symbolStaerke symbolThema; do
  assert_eq "Vorgabe optik.$w" "ja" "$(python3 -c "import json,sys; print('ja' if '$w' in json.load(open('orchard/standard.json'))['optik'] else 'nein')")"
  assert_eq "Einstellung optik.$w benutzt" "1" "$(grep -rl "optik.$w" orchard --include='*.qml' | head -1 | grep -c .)"
done
assert_eq "Seite Symbole in den Einstellungen" "1" "$(grep -c '{ id: "symbole", symbol:' orchard/module/einstellungen/Seiten.qml)"
assert_file orchard/module/einstellungen/SymbolThema.qml
# Das Thema kommt beim Start aus orchard-symbole (QS_ICON_THEME); ein fest eingetragenes Pragma würde es übergehen.
assert_eq "shell.qml ohne festes Symbol-Thema" "0" "$(grep -c 'pragma IconTheme' orchard/shell.qml)"
assert_eq "orchard-start setzt QS_ICON_THEME" "1" "$(grep -c 'orchard-symbole aktuell' bin/orchard-start)"
assert_eq "Programme ohne festes Symbol-Thema" "" "$(grep -l 'pragma IconTheme' orchard/*.qml || true)"
assert_eq "orchard-app setzt QS_ICON_THEME" "1" "$(grep -c 'orchard-symbole aktuell' bin/orchard-app)"
assert_eq "kein festes Papirus mehr in gsettings" "0" "$(grep -c '"icon-theme"' orchard/dienste/Hypr.qml)"

# --- orchard-symbole mit erfundenen Themen ---
S="$ROOT/bin/orchard-symbole"
D="$T/daten" Y="$T/sys" K="$T/konf" Z="$T/zustand"
thema() { # thema <wurzel> <name> [versteckt] [Verzeichnisse]
  mkdir -p "$1/$2"
  {
    printf '[Icon Theme]\nName=%s\n' "$2"
    [ -z "${3:-}" ] || printf 'Hidden=true\n'
    printf 'Directories=%s\n\n[64x64/apps]\nSize=64\n' "${4-64x64/apps}"
  } >"$1/$2/index.theme"
}
thema "$Y/icons" Papirus
mkdir -p "$Y/icons/Papirus/64x64/apps"
touch "$Y/icons/Papirus/64x64/apps/utilities-terminal.svg" "$Y/icons/Papirus/64x64/apps/firefox.svg"
thema "$Y/icons" Papirus-Dark
thema "$Y/icons" Papirus-Light
thema "$Y/icons" Adwaita versteckt
mkdir -p "$Y/icons/Adwaita/64x64/apps" && touch "$Y/icons/Adwaita/64x64/apps/folder.svg"
thema "$Y/icons" Leer versteckt
thema "$Y/icons" Zeiger "" ""
thema "$Y/icons" hicolor
thema "$D/icons" Eigenes
mkdir -p "$D/icons/Eigenes/64x64/apps" && touch "$D/icons/Eigenes/64x64/apps/web-browser.svg"
mkdir -p "$T/bin"
printf '#!/bin/sh\necho "$@" >>"%s/gsettings.log"\n' "$T" >"$T/bin/gsettings"
printf '#!/bin/sh\necho "$@" >>"%s/qs.log"\n' "$T" >"$T/bin/qs"
chmod +x "$T/bin/gsettings" "$T/bin/qs"
lauf() { env PATH="$T/bin:$PATH" HOME="$T/heim" XDG_DATA_HOME="$D" XDG_DATA_DIRS="$Y" XDG_CONFIG_HOME="$K" XDG_STATE_HOME="$Z" python3 "$S" "$@"; }

liste="$(lauf liste)"
feld() { printf '%s' "$liste" | python3 -c "import json,sys; d=json.load(sys.stdin); print($1)"; }
assert_eq "liste: Familien, Versteckte/Zeiger/hicolor weg, Adwaita da" "Adwaita Eigenes Papirus" "$(feld "' '.join(t['name'] for t in d['themen'])")"
assert_eq "liste: Standard" "Papirus" "$(feld "d['standard']")"
assert_eq "liste: Papirus hell/dunkel" "Papirus Papirus-Dark" "$(feld "' '.join(t['hell']+' '+t['dunkel'] for t in d['themen'] if t['name']=='Papirus')")"
assert_eq "liste: Vorschau aus dem Thema" "utilities-terminal.svg firefox.svg" "$(feld "' '.join(p.rsplit('/',1)[1] for t in d['themen'] if t['name']=='Papirus' for p in t['vorschau'])")"

mkdir -p "$K/gtk-3.0" "$K/qt6ct"
printf '[Settings]\ngtk-theme-name=adw-gtk3\ngtk-icon-theme-name=Alt\n' >"$K/gtk-3.0/settings.ini"
printf '[Appearance]\nstyle=Fusion\n\n[Fonts]\nfixed=x\n' >"$K/qt6ct/qt6ct.conf"
assert_eq "setze automatisch dunkel" "Papirus-Dark" "$(lauf setze automatisch dunkel)"
assert_eq "gsettings gesetzt" "set org.gnome.desktop.interface icon-theme Papirus-Dark" "$(tail -1 "$T/gsettings.log")"
assert_eq "kdeglobals angelegt" "$(printf '[Icons]\nTheme=Papirus-Dark')" "$(cat "$K/kdeglobals")"
assert_eq "gtk-3.0: nur der Schlüssel geändert" "$(printf '[Settings]\ngtk-theme-name=adw-gtk3\ngtk-icon-theme-name=Papirus-Dark')" "$(cat "$K/gtk-3.0/settings.ini")"
assert_not_file "$K/gtk-4.0/settings.ini"
assert_not_file "$K/qt5ct/qt5ct.conf"
assert_eq "qt6ct: im richtigen Abschnitt ergänzt" "$(printf '[Appearance]\nstyle=Fusion\nicon_theme=Papirus-Dark\n\n[Fonts]\nfixed=x')" "$(cat "$K/qt6ct/qt6ct.conf")"
assert_eq "aktuell nach setze" "Papirus-Dark" "$(lauf aktuell)"
assert_eq "setze Papirus hell" "Papirus" "$(lauf setze Papirus hell)"
assert_eq "setze genaue Variante bleibt" "Papirus-Dark" "$(lauf setze Papirus-Dark hell)"
assert_eq "setze Familie ohne Dunkel" "Eigenes" "$(lauf setze Eigenes dunkel)"
assert_eq "kdeglobals ohne doppelte Zeile" "1" "$(grep -c '^Theme=' "$K/kdeglobals")"
lauf setze Gibtsnicht dunkel >/dev/null 2>&1
assert_eq "unbekanntes Thema: Fehler 2" "2" "$?"
lauf setze ../../etc dunkel >/dev/null 2>&1
assert_eq "Pfad als Name: Fehler 2" "2" "$?"
assert_eq "Fehler ändert nichts" "Eigenes" "$(lauf aktuell)"
printf 'Weg\n' >"$Z/orchard/symbolthema"
assert_eq "aktuell: deinstalliertes Thema → Standard" "Papirus-Dark" "$(lauf aktuell)"
rm -f "$Z/orchard/symbolthema"
assert_eq "aktuell ohne Wahl" "Papirus-Dark" "$(lauf aktuell)"
lauf setze Papirus dunkel bunt >/dev/null 2>&1
assert_eq "falscher Modus: Fehler 2" "2" "$?"

# neustart nur, wenn orchard-start wacht (es hält start.lock)
lauf neustart 2>/dev/null
assert_eq "neustart ohne orchard-start: Fehler" "1" "$?"
assert_not_file "$T/qs.log"
# orchard-start nachstellen: start.lock halten (flock wie dort) und währenddessen neu starten.
python3 -c 'import fcntl, subprocess, sys
f = open(sys.argv[1], "w")
fcntl.flock(f, fcntl.LOCK_EX)
sys.exit(subprocess.call(sys.argv[2:]))' "$Z/orchard/start.lock" env PATH="$T/bin:$PATH" HOME="$T/heim" XDG_STATE_HOME="$Z" python3 "$S" neustart
assert_eq "neustart mit orchard-start" "0" "$?"
assert_eq "neustart beendet die Shell" "-c orchard kill" "$(cat "$T/qs.log" 2>/dev/null)"
assert_file "$Z/orchard/neustart"

# Sprache
assert_eq "Hilfe deutsch" "Aufruf:" "$(env -u ORCHARD_LANG LANG=de_DE.UTF-8 python3 "$S" --help | cut -d' ' -f1 | head -1)"
assert_eq "Hilfe englisch" "Usage:" "$(env -u ORCHARD_LANG LANG=C python3 "$S" --help | cut -d' ' -f1 | head -1)"
assert_eq "Fehler englisch" "Error:" "$(env ORCHARD_LANG=en PATH="$T/bin:$PATH" XDG_DATA_DIRS="$Y" XDG_DATA_HOME="$D" XDG_CONFIG_HOME="$K" XDG_STATE_HOME="$Z" python3 "$S" setze Nix 2>&1 | cut -d' ' -f1)"
finish
