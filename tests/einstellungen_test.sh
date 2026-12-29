#!/usr/bin/env bash
# Prüft die Systemseiten der Einstellungen: Symbole (dev/einstellungssymbole.py), Seiten und bin/orchard-system.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
cd "$ROOT" || exit 1
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT

# --- Symbole: der Generator erzeugt genau das, was im Repo liegt ---
mkdir -p "$T/kopie/orchard/bilder"
cp -R dev "$T/kopie/"
cp -R orchard/bilder/einstellungen "$T/kopie/orchard/bilder/"
python3 "$T/kopie/dev/einstellungssymbole.py"
assert_eq "Seitensymbole entsprechen dev/einstellungssymbole.py" "" "$(diff -r orchard/bilder/einstellungen "$T/kopie/orchard/bilder/einstellungen")"

S=orchard/module/einstellungen/Seiten.qml
# Jede Seite der Liste hat ein gezeichnetes Symbol und eine eigene Farbe.
seiten="$(sed -n '/_zuordnung: ({/,/})/p' "$S" | grep -oE '[a-z]+: \["[a-z]+", "#[0-9a-f]{6}"\]' | cut -d: -f1)"
assert_eq "Seitenliste gefunden" "ja" "$([ "$(printf '%s\n' "$seiten" | wc -l)" -ge 30 ] && echo ja)"
for s in $seiten; do
  assert_file "orchard/bilder/einstellungen/$s.svg"
  assert_eq "Seite $s beschrieben" "1" "$(grep -c "{ id: \"$s\", symbol:" "$S")"
done
for s in wlan bluetooth bildschirm maus datumzeit benutzer standardapps speicher datenschutz; do
  assert_eq "neue Seite $s in der Liste" "1" "$(printf '%s\n' "$seiten" | grep -cx "$s")"
done
# Seitenleiste ohne Schriftsymbole: SeitenSymbol zeichnet.
assert_eq "SeitenReiter zeichnet das Seitensymbol" "1" "$(grep -c 'SeitenSymbol {' orchard/module/einstellungen/SeitenReiter.qml)"
assert_eq "SeitenReiter ohne Schriftsymbol" "0" "$(grep -c '^    Symbol {' orchard/module/einstellungen/SeitenReiter.qml)"
assert_eq "Vorgabe einstellungen.symbolStil" "farbig" "$(python3 -c "import json; print(json.load(open('orchard/standard.json'))['einstellungen']['symbolStil'])")"
# Jede Bau-Datei der Seiten gibt es.
while IFS= read -r d; do
  assert_file "orchard/module/einstellungen/$d.qml"
done < <(grep -oE 'datei: "[A-Za-z]+"' "$S" | cut -d'"' -f2 | sort -u)

# Root nur über polkit (hostnamectl/timedatectl) oder sichtbar im Terminal; sudo nur für pacman, nie --noconfirm.
assert_eq "kein sudo außer pacman" "" "$(grep -rhoE '"sudo", "[a-z-]+' orchard/module/einstellungen | grep -v '"pacman' || true)"
assert_eq "kein --noconfirm" "" "$(grep -rl -- '"--noconfirm"' orchard/module/einstellungen bin/orchard-system || true)"
assert_eq "kein pkexec mit Shell" "" "$(grep -rn 'pkexec.*"sh"' orchard/module/einstellungen || true)"

# --- Hyprland übernimmt Bildschirm, Tastatur und Maus aus hypr-werte.lua ---
if command -v lua >/dev/null 2>&1; then
  H="$T/hypr"
  mkdir -p "$H/.config/orchard" "$H/.config/quickshell/orchard" "$H/.config/hypr" "$H/etc"
  cp hypr/belegung.lua "$H/.config/hypr/"
  cp orchard/tasten.json "$H/.config/quickshell/orchard/"
  echo "KEYMAP=de" >"$H/etc/vconsole.conf"
  sed 's/"env", "monitor", /"env", /' tests/hypr_attrappe.lua >"$T/attrappe.lua"
  # Monitor-Ausgabe: Attrappe so ändern, dass hl.monitor druckt (nach der Tabelle hl, vor dofile).
  sed -i.bak 's/^dofile(datei)$/hl.monitor = function(t) print("monitor " .. t.output .. " " .. t.mode) end\ndofile(datei)/' "$T/attrappe.lua"
  cat >"$H/.config/orchard/hypr-werte.lua" <<'LUA'
return {
    modi = { ["eDP-1"] = "1366x768@60.00", ["HDMI-A-1"] = "1920x1080@75.00" },
    tastatur = "de,us",
    tastatur_variante = "nodeadkeys,",
    tastatur_optionen = "grp:alt_shift_toggle",
    wiederholung_verzoegerung = 400,
    wiederholung_rate = 25,
    maus_tempo = -0.50,
    maus_profil = "flat",
    maus_natuerlich = true,
    linkshaender = true,
    tippen_klicken = false,
    tipp_sperre = false,
    touchpad_scroll = 0.60,
}
LUA
  OUT="$(HOME="$H" XDG_CONFIG_HOME="" lua "$T/attrappe.lua" hypr/hyprland.lua "$H" 2>&1)"
  for z in "monitor eDP-1 1366x768@60.00" "monitor HDMI-A-1 1920x1080@75.00" "monitor  preferred" \
    "config.input.kb_layout=de,us" "config.input.kb_variant=nodeadkeys," "config.input.kb_options=grp:alt_shift_toggle" \
    "config.input.repeat_delay=400" "config.input.repeat_rate=25" "config.input.sensitivity=-0.5" "config.input.accel_profile=flat" \
    "config.input.natural_scroll=true" "config.input.left_handed=true" "config.input.touchpad.tap_to_click=false" \
    "config.input.touchpad.disable_while_typing=false" "config.input.touchpad.scroll_factor=0.6"; do
    assert_eq "Hyprland: $z" "1" "$(printf '%s\n' "$OUT" | grep -cxF "$z")"
  done
  # Ohne eigene Werte: Systembelegung und die alten Vorgaben.
  rm "$H/.config/orchard/hypr-werte.lua"
  OUT="$(HOME="$H" XDG_CONFIG_HOME="" lua "$T/attrappe.lua" hypr/hyprland.lua "$H" 2>&1)"
  for z in "config.input.kb_layout=de" "config.input.repeat_delay=280" "config.input.repeat_rate=32" "config.input.sensitivity=0" \
    "config.input.accel_profile=adaptive" "config.input.touchpad.tap_to_click=true" "config.input.kb_options="; do
    assert_eq "Hyprland-Vorgabe: $z" "1" "$(printf '%s\n' "$OUT" | grep -cxF "$z")"
  done
  assert_eq "ohne Werte nur der allgemeine Bildschirm" "1" "$(printf '%s\n' "$OUT" | grep -c '^monitor ')"
fi
# Hypr.qml schreibt die neuen Schlüssel.
for k in modi tastatur_optionen wiederholung_rate maus_tempo maus_profil linkshaender tippen_klicken tipp_sperre touchpad_scroll; do
  assert_eq "Hypr.qml schreibt $k" "1" "$(grep -c "\[\"$k\"" orchard/dienste/Hypr.qml)"
done

# --- Einstellungsfenster: neue Einstellungen mit Vorgabe und Zeile, Bedienung per Tastatur, Rückgängig, Leerzustand ---
for k in geaenderteZeigen hervorheben rueckgaengig trefferMax; do
  assert_eq "Vorgabe einstellungen.$k" "ja" "$(python3 -c "import json; print('ja' if '$k' in json.load(open('orchard/standard.json'))['einstellungen'] else 'nein')")"
  assert_eq "Zeile einstellungen.$k in Seiten.qml" "1" "$(grep -c "w: \"einstellungen.$k\"" "$S")"
done
F=orchard/module/einstellungen/Einstellungsfenster.qml
for muster in 'sequences: \[StandardKey.Find\]' 'sequence: "Alt\+Left"' 'sequence: "Alt\+Right"' 'function setzeZurueck' 'function rueckgaengig' 'Leer {' 'Finden.geaendert' 'trefferMax: Math.max' 'Keys.onDownPressed: fenster.blaettern'; do
  assert_eq "Einstellungsfenster: $muster" "ja" "$(grep -qE "$muster" "$F" && echo ja)"
done
# Typo-Skala: keine handgesetzte kleine Schrift mehr in den Einstellungen.
assert_eq "Einstellungen nutzen stufe statt groesse: Optik.klein" "" "$(grep -rln 'groesse: Optik.klein$' orchard/module/einstellungen || true)"
# Ein Dauer-Timer darf es nicht geben: der Rückgängig-Timer läuft nur nach einem Zurücksetzen (restart, kein repeat).
assert_eq "kein wiederholender Timer im Einstellungsfenster" "0" "$(grep -c 'repeat: true' "$F")"

# --- Suche: Treffer-Hervorhebung, Gruppenpfad, Geändert-Liste, Vorgabe in Worten (finden.js, mit node) ---
if command -v node >/dev/null 2>&1; then
  { sed '/^\.pragma/d' orchard/module/einstellungen/finden.js; cat <<'JS'; } >"$T/finden.js"
const f = [];
const pr = (name, ist, soll) => f.push([name, JSON.stringify(ist), JSON.stringify(soll)]);
pr("Stellen oe für ö", stellen("Schriftgröße", "groesse"), [[7, 12]]);
pr("Suche oe für ö", suche([{ id: "s", de: "S", en: "S", punkte: [{ w: "x", art: "regler", de: "Schriftgröße", en: "Font size" }] }], "groesse").length, 1);
pr("Suche Bluetooth bleibt", suche([{ id: "s", de: "S", en: "S", punkte: [{ w: "x", art: "schalter", de: "Bluetooth", en: "Bluetooth" }] }], "bluet").length, 1);
pr("Stellen mit Umlaut", stellen("Schriftgröße", "grosse"), [[7, 12]]);
pr("Stellen ß→ss", stellen("Größe der Leiste", "grosse leiste"), [[0, 5], [10, 16]]);
pr("Stellen überlappend zusammen", stellen("Terminal", "term rmin"), [[0, 6]]);
pr("Stellen mehrfach", stellen("an an", "an"), [[0, 2], [3, 5]]);
pr("Stellen leer", stellen("Text", "  "), []);
pr("markiere maskiert", markiere("<b>Größe</b>", "grösse", "#fff"), "&lt;b&gt;<b><font color=\"#fff\">Größe</font></b>&lt;/b&gt;");
pr("markiere ohne Treffer", markiere("A & B", "x", "#fff"), "A &amp; B");
const seiten = [
  { id: "a", de: "A", en: "A", symbol: "x", punkte: [{ w: "a.eins", art: "schalter", de: "Eins", en: "One" }, { art: "gruppe", de: "Kopf", en: "Head" }, { w: "a.zwei", art: "regler", de: "Zwei", en: "Two" }, { art: "bau", datei: "X", de: "Bau", en: "Build" }] },
  { id: "b", de: "B", en: "B", symbol: "y", punkte: [{ w: "b.drei", art: "text", de: "Drei", en: "Three" }] }];
const g = geaendert(seiten, w => w !== "a.eins");
pr("geaendert Seiten", g.map(x => x.seite), ["a", "b"]);
pr("geaendert Punkte", g[0].punkte.map(p => p.w), ["a.zwei"]);
pr("geaendert Gruppenpfad", g[0].punkte[0]._kopf, ["Kopf", "Head"]);
pr("geaendert nichts", geaendert(seiten, () => false), []);
pr("Suche liefert Gruppenpfad", suche(seiten, "zwei")[0].punkte[0]._kopf, ["Kopf", "Head"]);
pr("Suche ohne Gruppe", suche(seiten, "eins")[0].punkte[0]._kopf, null);
pr("Vorgabe Schalter", vorgabeText({ art: "schalter" }, false), ["Aus", "Off"]);
pr("Vorgabe Wahl", vorgabeText({ art: "wahl", werte: [["x", "Ix", "Ex"]] }, "x"), ["Ix", "Ex"]);
pr("Vorgabe Wahl unbekannt", vorgabeText({ art: "wahl", werte: [] }, "x"), null);
pr("Vorgabe Regler", vorgabeText({ art: "regler", einheit: "px" }, 1.5), ["1,5 px", "1.5 px"]);
pr("Vorgabe Text leer", vorgabeText({ art: "text" }, ""), ["leer", "empty"]);
pr("Vorgabe Karten", vorgabeText({ art: "karten" }, []), null);
const b = f.find(x => x[1] !== x[2]);
console.log(b ? b[0] + ": " + b[1] + " statt " + b[2] : "gut");
JS
  assert_eq "finden.js: Hervorhebung, Geändert, Vorgabe" "gut" "$(node "$T/finden.js" 2>&1)"
else
  echo "Hinweis: node fehlt – finden.js-Rechnungen übersprungen"
fi

# --- bin/orchard-system ---
assert_eq "orchard-system ist ausführbar" "ja" "$([ -x bin/orchard-system ] && echo ja)"
aus="$(python3 tests/einstellungen_test.py 2>&1)"
code=$?
# Seiten.qml kennt verschachtelte Bedingungen (wenn: [[…], […]]); die Suche muss sie genauso lesen wie Punkt.qml,
# sonst „TypeError: Property 'split' … is not a function“ beim Tippen in der Suche.
for f in orchard/module/einstellungen/Punkt.qml orchard/module/suche/Quellen.qml; do
  assert_eq "$(basename "$f") liest verschachtelte wenn-Bedingungen" "1" "$(grep -c 'typeof p.wenn\[0\] === "string"' "$ROOT/$f")"
done
assert_eq "einstellungen_test.py" "0" "$code"
if [ "$code" = 0 ]; then printf '%s\n' "$aus" | grep '^Ran '; else printf '%s\n' "$aus" | tail -60; fi
finish
