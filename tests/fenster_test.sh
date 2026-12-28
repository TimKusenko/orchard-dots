#!/usr/bin/env bash
# Prüft Fensterknöpfe, Menüleiste und das Ausblenden der Leiste: orchard-fenster mit Attrappen von hyprctl/hyprpm,
# die Rechnungen (menues.js, belegt.js) mit node, hyprbars in hyprland.lua mit der Lua-Attrappe.
set -uo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$REPO/tests/lib.sh"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
hat() { case "$1" in *"$2"*) echo ja ;; *) echo nein ;; esac; }

# --- orchard-fenster mit Attrappen ---------------------------------------------------------------
mkdir -p "$TMP/bin"
for p in hyprctl hyprpm swaymsg; do
  # shellcheck disable=SC2016 # $@ und $1 gehören in die Attrappe
  printf '#!/usr/bin/env bash\nprintf "%%s|" "%s" "$@" >>"%s/aufrufe"; echo >>"%s/aufrufe"\n[ "%s $1" != "hyprpm list" ] || cat "%s/liste" 2>/dev/null\nexit 0\n' \
    "$p" "$TMP" "$TMP" "$p" "$TMP" >"$TMP/bin/$p"
  chmod +x "$TMP/bin/$p"
done
lauf() { : >"$TMP/aufrufe"; PATH="$TMP/bin:$PATH" HYPRLAND_INSTANCE_SIGNATURE="${SIG-probe}" SWAYSOCK="${SOCK-}" bash "$REPO/bin/orchard-fenster" "$@" >"$TMP/aus" 2>&1; echo $?; }

assert_eq "schliessen geht an Hyprland" "0" "$(lauf schliessen)"
assert_eq "schliessen: Lua-Ausdruck" "hyprctl|dispatch|hl.dsp.window.close({  })|" "$(cat "$TMP/aufrufe")"
lauf ausblenden >/dev/null
assert_eq "ausblenden: auf die Sonderfläche minimiert, ohne mitzugehen" "ja" "$(hat "$(cat "$TMP/aufrufe")" 'hl.dsp.window.move({ workspace = "special:minimiert", follow = false })')"
lauf vollbild >/dev/null
assert_eq "vollbild schaltet um" "ja" "$(hat "$(cat "$TMP/aufrufe")" 'fullscreen({ mode = "fullscreen", action = "toggle" })')"
lauf maximieren >/dev/null
assert_eq "maximieren" "ja" "$(hat "$(cat "$TMP/aufrufe")" 'mode = "maximized"')"
lauf ausblenden address:0x5a1b >/dev/null
assert_eq "bestimmtes Fenster" "ja" "$(hat "$(cat "$TMP/aufrufe")" 'follow = false, window = "address:0x5a1b" })')"
assert_eq "freier Text als Fenster abgelehnt" "64" "$(lauf schliessen 'address:0x1"); os.exit()')"
assert_eq "abgelehnt: nichts aufgerufen" "" "$(cat "$TMP/aufrufe")"
cat >"$TMP/bin/hyprctl" <<EOF
#!/usr/bin/env bash
printf "%s|" hyprctl "\$@" >>"$TMP/aufrufe"; echo >>"$TMP/aufrufe"
case "\$2" in hl.dsp.*) echo "Invalid dispatcher" ;; *) echo ok ;; esac
EOF
lauf ausblenden address:0x5a1b >/dev/null
assert_eq "altes Hyprland: alte Schreibweise als Ersatz" "hyprctl|dispatch|movetoworkspacesilent|special:minimiert,address:0x5a1b|" "$(sed -n 2p "$TMP/aufrufe")"
printf '#!/usr/bin/env bash\nprintf "%%s|" hyprctl "$@" >>"%s/aufrufe"; echo >>"%s/aufrufe"\n' "$TMP" "$TMP" >"$TMP/bin/hyprctl"
lauf ausgeblendete >/dev/null
assert_eq "ausgeblendete zeigen" "ja" "$(hat "$(cat "$TMP/aufrufe")" 'toggle_special("minimiert")')"
assert_eq "unbekannter Befehl" "64" "$(lauf unsinn)"
SIG="" SOCK="/tmp/sway.sock" lauf ausblenden >/dev/null
assert_eq "ohne Hyprland: sway-Ersatz" "swaymsg|move|scratchpad|" "$(cat "$TMP/aufrufe")"

# Einrichten: hyprpm als Benutzer, Quelle nur hinzufügen, wenn sie fehlt; nachbauen nur, wenn eingerichtet.
assert_eq "einrichten läuft" "0" "$(lauf einrichten)"
assert_eq "einrichten: update, add, enable, reload" "hyprpm|update| hyprpm|list| hyprpm|add|https://github.com/hyprwm/hyprland-plugins| hyprpm|enable|hyprbars| hyprpm|reload|" "$(tr '\n' ' ' <"$TMP/aufrufe" | sed 's/ $//')"
echo "hyprland-plugins hyprbars" >"$TMP/liste"
lauf einrichten >/dev/null
assert_eq "Quelle schon da: kein zweites add" "nein" "$(hat "$(cat "$TMP/aufrufe")" "hyprpm|add")"
lauf nachbauen >/dev/null
assert_eq "nachbauen: hyprpm update" "ja" "$(hat "$(cat "$TMP/aufrufe")" "hyprpm|update|")"
rm "$TMP/liste"
lauf nachbauen >/dev/null
assert_eq "nie eingerichtet: nichts nachzubauen" "nein" "$(hat "$(cat "$TMP/aufrufe")" "hyprpm|update|")"
assert_eq "laden stört nie" "0" "$(SIG="" lauf laden)"
assert_eq "kein sudo, kein root im Skript" "" "$(grep -nE '^[^#]*\b(sudo|pkexec)\b' "$REPO/bin/orchard-fenster" || true)"

# --- hyprbars in hyprland.lua --------------------------------------------------------------------
if command -v lua >/dev/null 2>&1; then
  H="$TMP/heim"
  mkdir -p "$H/.config/orchard" "$H/.config/quickshell/orchard" "$H/.config/hypr" "$H/etc"
  cp "$REPO/hypr/belegung.lua" "$H/.config/hypr/"
  cp "$REPO/orchard/tasten.json" "$H/.config/quickshell/orchard/"
  echo "KEYMAP=us" >"$H/etc/vconsole.conf"
  hl() { HOME="$H" XDG_CONFIG_HOME="" lua "$REPO/tests/hypr_attrappe.lua" "$REPO/hypr/hyprland.lua" "$H" 2>&1; }
  OUT="$(hl)"
  assert_eq "ohne Zusatzmodul: keine Knöpfe, Start lädt es" "nein ja" "$(hat "$OUT" "knopf ") $(hat "$OUT" "exec orchard-fenster laden")"
  OUT="$(ATTRAPPE_HYPRBARS=1 hl)"
  assert_eq "drei Knöpfe von links: rot, gelb, grün" "ff5f57 febc2e 28c840" "$(printf '%s\n' "$OUT" | sed -n 's/^knopf [^ ]* rgb(\([0-9a-f]*\)).*/\1/p' | tr '\n' ' ' | sed 's/ $//')"
  assert_eq "Knöpfe links, an" "ja ja" "$(hat "$OUT" "config.plugin.hyprbars.bar_buttons_alignment=left") $(hat "$OUT" "config.plugin.hyprbars.enabled=true")"
  assert_eq "Knöpfe rufen orchard-fenster" "3" "$(printf '%s\n' "$OUT" | grep -c '^knopf .* orchard-fenster ')"
  echo 'return { knoepfe_fremd = false, knoepfe_seite = "rechts" }' >"$H/.config/orchard/hypr-werte.lua"
  OUT="$(ATTRAPPE_HYPRBARS=1 hl)"
  assert_eq "aus: Leisten aus, Start lädt nichts" "ja nein" "$(hat "$OUT" "config.plugin.hyprbars.enabled=false") $(hat "$OUT" "exec orchard-fenster laden")"
  assert_eq "rechts" "ja" "$(hat "$OUT" "config.plugin.hyprbars.bar_buttons_alignment=right")"
  assert_eq "Taste zum Ausblenden" "ja" "$(hat "$OUT" "bind SUPER + H => ")"
else
  echo "Hinweis: lua fehlt – hyprland.lua übersprungen"
fi

# --- Rechnungen ----------------------------------------------------------------------------------
if command -v node >/dev/null 2>&1; then
  { sed '/^\.pragma/d' "$REPO/orchard/apps/gemeinsam/menues.js"; cat <<'JS'; } >"$TMP/m.js"
const o = sauber(orchard("Notizen", [{ id: "ablage", punkte: [{ id: "neu", de: "Neue Notiz", en: "New Note", taste: "Strg+N" }] }, { id: "gehe", de: "Gehe zu", punkte: [{ id: "x", de: "X" }] }, { id: "kaputt id", punkte: [{ id: "y" }] }], true));
const titel = o.map(m => m.de).join(",");
const ablage = o.find(m => m.id === "ablage").punkte.map(p => p.strich ? "-" : p.id).join(",");
const f = [
  [titel, "Notizen,Ablage,Bearbeiten,Darstellung,Gehe zu,Fenster,Hilfe"],
  [ablage, "neu,-,fenster.schliessen"],
  [o[0].fett && o[0].punkte[0].id, "app.einstellungen"],
  [o.find(m => m.id === "bearbeiten").punkte.filter(p => !p.strich).length, 6],
  [allgemein("Firefox").map(m => m.id).join(","), "app,fenster,hilfe"],
  [allgemein("Firefox")[1].punkte.filter(p => !p.strich).map(p => p.id.split(".")[1]).join(","), "ausblenden,maximieren,vollbild,links,rechts,schweben,ausgeblendete,schliessen"],
  [wer("fenster.vollbild") + wer("hilfe.tasten") + wer("app.einstellungen") + wer("neu") + wer("app.beenden") + wer("bearbeiten.copy"), "leisteleisteleisteappappapp"],
  [sauber([{ id: "a", punkte: [{ id: "b; rm" }, { strich: true }, { id: "c", de: "C", aus: true }] }])[0].punkte.map(p => p.strich ? "-" : p.id + p.aus).join(","), "-,ctrue"],
  [sauber("unsinn").length, 0],
  [orchard("Rechner", [], false)[0].punkte[0].id, "fenster.ausblenden"]
];
const i = f.findIndex(([ist, soll]) => ist !== soll);
console.log(i < 0 ? "gut" : "Fall " + i + ": " + JSON.stringify(f[i][0]));
JS
  assert_eq "Menüs rechnen richtig" "gut" "$(node "$TMP/m.js" 2>&1)"
  { sed '/^\.pragma/d' "$REPO/orchard/module/leiste/belegt.js"; cat <<'JS'; } >"$TMP/b.js"
const b = { x: 0, y: 0, width: 1366, height: 768, arbeitsflaeche: 1, besondere: 0 };
const mon = { name: "HDMI-A-1", x: 1920, y: 0, width: 2560, height: 1440, scale: 2, transform: 0, activeWorkspace: { address: "3", id: 3, type: "normal", name: "3" }, specialWorkspace: { address: "", type: "", name: "" } };
const w = (o) => Object.assign({ at: [300, 200], size: [600, 400], floating: true, fullscreen: 0, mapped: true, hidden: false, workspace: { id: 1 } }, o);
const f = [
  [belegt([], b, "oben", 52), false],
  [belegt([w({})], b, "oben", 52), false],                                  // schwebt in der Mitte
  [belegt([w({ floating: false, at: [10, 10] })], b, "oben", 52), true],      // gekachelt
  [belegt([w({ at: [300, 30] })], b, "oben", 52), true],                     // schwebend bis in die Leiste
  [belegt([w({ fullscreen: 1 })], b, "oben", 52), true],                     // maximiert
  [belegt([w({ floating: false, workspace: { id: 2 } })], b, "oben", 52), false], // andere Arbeitsfläche
  [belegt([w({ floating: false, workspace: { id: -98 } })], b, "oben", 52), false], // ausgeblendet („minimiert“)
  [belegt([w({ floating: false, workspace: { id: -98 } })], Object.assign({}, b, { besondere: -98 }), "oben", 52), true],
  [belegt([w({ floating: false, at: [1500, 10] })], b, "oben", 52), false],  // anderer Bildschirm
  [belegt([w({ floating: false, hidden: true })], b, "oben", 52), false],
  [belegt([w({ at: [300, 700], size: [600, 40] })], b, "unten", 52), true],
  [belegt([w({ at: [300, 30] })], b, "unten", 52), false],
  [belegt([null, w({ floating: false })], b, "oben", 52), true],
  [modus("nie") + modus("immer") + modus("automatisch") + modus(true), "nieimmerautomatischautomatisch"],
  // Quickshell reicht Listen als QVariantList durch (Array.isArray falsch): zählt trotzdem.
  [belegt([w({ floating: false, at: { length: 2, 0: 0, 1: 46 }, size: { length: 2, 0: 1366, 1: 700 } })], b, "oben", 52), true],
  [belegt({ length: 1, 0: w({ floating: false }) }, b, "oben", 52), true],
  [belegt([w({ at: { length: 2, 0: 300, 1: 30 }, size: { length: 2, 0: 600, 1: 400 } })], b, "oben", 52), true],
  // Hyprland 0.57: hyprctl -j monitors (besondere Fläche nur mit Namen) → Bildschirm in logischen Punkten.
  [JSON.stringify(bildschirm(mon)), '{"x":1920,"y":0,"width":1280,"height":720,"arbeitsflaeche":3,"besondere":0,"besondereName":""}'],
  [bildschirm({ name: "leer", width: 0, height: 0 }), null],
  [bildschirm(null), null],
  [bildschirm({ width: 1080, height: 1920, transform: 1, scale: 1 }).width, 1920],
  [belegt([w({ floating: false, workspace: { id: -98, name: "special:minimiert" } })], bildschirm(Object.assign({}, mon, { x: 0, specialWorkspace: { name: "special:minimiert" } })), "oben", 52), true],
  [belegt([w({ floating: false, workspace: { id: -97, name: "special:anders" } })], bildschirm(Object.assign({}, mon, { x: 0, specialWorkspace: { name: "special:minimiert" } })), "oben", 52), false],
  [belegt([w({ floating: false, workspace: { id: 3, name: "3" } })], bildschirm(mon), "oben", 52), false], // liegt links daneben
  [belegt([w({ floating: false, at: [1920, 0], workspace: { id: 3, name: "3" } })], bildschirm(mon), "oben", 52), true]
];
const i = f.findIndex(([ist, soll]) => ist !== soll);
console.log(i < 0 ? "gut" : "Fall " + i + ": " + f[i][0]);
JS
  assert_eq "Leiste: belegt rechnet richtig" "gut" "$(node "$TMP/b.js" 2>&1)"
else
  echo "Hinweis: node fehlt – Rechnungen übersprungen"
fi
# Leiste (Welle 9): eigene Monitorabfrage statt der leeren Quickshell-Monitore, kein Platz bei „automatisch“,
# der Übersichts-Fühler oben weicht, solange die Leiste weg ist.
L="$REPO/orchard/module/leiste/Leiste.qml"
H="$REPO/orchard/dienste/Hypr.qml"
assert_eq "Hypr fragt die Bildschirme selbst ab" "ja ja" "$(grep -q 'command: \["hyprctl", "-j", "monitors"\]' "$H" && echo ja) $(grep -q 'Belegt.bildschirm(monitore\[bildschirm\])' "$H" && echo ja)"
assert_eq "ohne Hyprland keine Abfrage" "1" "$(grep -c 'if (!wurzel.mitHyprland)' "$H")"
assert_eq "Platz nur bei nie/Fernzugriff/ohne Fensterangaben" "ja ja" "$(grep -q 'exclusiveZone: reserviert ? hoehe + abstand : 0' "$L" && echo ja) $(grep -q 'ausblenden === "automatisch" && !Hypr.fensterBekannt' "$L" && echo ja)"
assert_eq "Leiste meldet, wann sie oben weg ist" "ja" "$(grep -q 'onObenWegChanged: Flaechen.setzeLeisteWeg(modelData.name, obenWeg)' "$L" && echo ja)"
assert_eq "Übersichts-Fühler weicht der weggeglittenen Leiste" "1" "$(grep -c 'Flaechen.leisteWeg\[modelData.name\] !== true' "$REPO/orchard/module/raender/Raender.qml")"
# Fremde Programme (Welle 9): ohne hyprbars stehen die drei Punkte in der Leiste vor dem Programmnamen.
T="$REPO/orchard/module/leiste/teile/TeilAppmenue.qml"
K="$REPO/orchard/apps/gemeinsam/Fensterknoepfe.qml"
assert_eq "Leiste zeigt Punkte für fremde Fenster" "1" "$(grep -c 'Gemeinsam.Fensterknoepfe {' "$T")"
assert_eq "nur fremde, nur mit Einstellung, nicht doppelt mit hyprbars" "ja" "$(grep -q 'fremd && Einstellungen.wert("fenster.knoepfeFremd", true) === true && !Hypr.leistenDa' "$T" && echo ja)"
assert_eq "Orchard-Fenster sind nicht fremd" "ja" "$(grep -q 'orchard === "" && appId !== "" && !/\^(orchard-.\*|org\\.quickshell)\$/.test(appId)' "$T" && echo ja)"
assert_eq "Menütitel rücken um die Punkte" "1" "$(grep -c 'let summe = punkteBreite;' "$T")"
assert_eq "Hypr erkennt geladenes hyprbars" "ja ja" "$(grep -q 'command: \["hyprctl", "plugin", "list"\]' "$H" && echo ja) $(grep -q '/hyprbars/i.test(text)' "$H" && echo ja)"
assert_eq "nach Neuladen wird neu gefragt" "ja" "$(grep -q '"configreloaded", ' "$H" && echo ja)"
assert_eq "Knöpfe: Adresse nur geprüft weiter" "1" "$(grep -c '/\^address:0x\[0-9a-fA-F\]{1,16}\$/.test(adresse)' "$K")"
assert_eq "Knöpfe: Schließen ohne ziel geht an orchard-fenster" "ja" "$(grep -q 'if (was === "schliessen" && (eigenesSchliessen || ziel))' "$K" && echo ja)"
if command -v node >/dev/null 2>&1; then
  # Der Befehl, den die Punkte bauen: Schließen eines fremden Fensters, Alt+Vollbild = maximieren, Unsinn fällt weg.
  { sed -n '/^    function tu(was, alt) {/,/^    }/p' "$K" | sed 's/^    function/function/'; cat <<'JS'; } >"$TMP/k.js"
let aufrufe = [], adresse = "", eigenesSchliessen = false, ziel = null;
const Quickshell = { execDetached: b => aufrufe.push(b.join(" ")) };
const schliessen = () => aufrufe.push("eigen");
adresse = "address:0xaaab1f9ae3f0"; tu("schliessen", false);
adresse = "address:0x1\"); os.exit()"; tu("vollbild", true);
adresse = ""; ziel = { visible: true }; tu("schliessen", false);
console.log(aufrufe.join("|") + "|" + ziel.visible);
JS
  assert_eq "Knöpfe bauen die richtigen Befehle" "orchard-fenster schliessen address:0xaaab1f9ae3f0|orchard-fenster maximieren|false" "$(node "$TMP/k.js" 2>&1)"
fi

# --- Einbau ------------------------------------------------------------------------------------
O="$REPO/orchard"
assert_file "$O/apps/gemeinsam/Fensterknoepfe.qml"
assert_eq "AppFenster hat die Knöpfe" "1" "$(grep -c '^    Fensterknoepfe {' "$O/bausteine/AppFenster.qml")"
for a in assistent dateien fotos geschaeft infrastruktur laden monitor musik notizen passwoerter rechner video kamera kalender uhr alltag; do
  assert_eq "$a nutzt AppFenster" "ja" "$(grep -q 'AppFenster {' "$O/$a.qml" && echo ja || echo nein)"
  assert_eq "$a schaltet die Knöpfe nicht ab" "" "$(grep -n 'knoepfe: false' "$O/$a.qml" || true)"
done
assert_eq "orchard-app nennt das Programm" "1" "$(grep -c "ORCHARD_APP=\"\\\$name\"" "$REPO/bin/orchard-app")"
assert_eq "Menüleiste im Katalog" "ja" "$(grep -q 'id: "appmenue".*datei: "Appmenue"' "$O/module/leiste/Teile.qml" && echo ja || echo nein)"
assert_file "$O/module/leiste/teile/TeilAppmenue.qml"
assert_file "$O/module/leiste/info/InfoListe.qml"
std() { python3 -c 'import json,sys; d=json.load(open(sys.argv[1])); print(d[sys.argv[2]][sys.argv[3]])' "$O/standard.json" "$@"; }
assert_eq "Vorgabe leiste.ausblenden" "automatisch" "$(std leiste ausblenden)"
assert_eq "Vorgabe fenster.knoepfeFremd" "True" "$(std fenster knoepfeFremd)"
assert_eq "Vorgabe fenster.knoepfeSeite" "links" "$(std fenster knoepfeSeite)"
for w in leiste.ausblenden fenster.knoepfeFremd fenster.knoepfeSeite; do
  assert_eq "Einstellung $w in Seiten.qml" "1" "$(grep -c "w: \"$w\"" "$O/module/einstellungen/Seiten.qml")"
done
assert_eq "alte Einstellung weg" "" "$(grep -rn 'leiste.automatischAusblenden\|"automatischAusblenden": false, "farbig"' "$O" || true)"
assert_eq "Aktualisieren baut die Knöpfe nach" "ja" "$(grep -q 'orchard-fenster", "nachbauen"' "$REPO/bin/orchard-aktualisieren" && echo ja || echo nein)"
assert_eq "Installation richtet die Knöpfe ein" "ja" "$(grep -q 'orchard-fenster" einrichten' "$REPO/install.sh" && echo ja || echo nein)"
finish
