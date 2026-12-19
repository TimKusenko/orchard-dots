#!/usr/bin/env bash
# Prüft styles/apple/ und home/.local/bin/orchard-style gegen ein Fake-Home mit
# Stub-Befehlen (caelestia, hyprctl, id). Nichts davon berührt das echte Home.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
STYLE="$ROOT/home/.local/bin/orchard-style"
A="$ROOT/styles/apple"
CFG="$ROOT/shell/plugin/src/Caelestia/Config"

TMP="$(mktemp -d)"
trap 'chmod -R u+rwx "$TMP" 2>/dev/null; rm -rf "$TMP"' EXIT
if ! command -v jq >/dev/null 2>&1; then
  echo "FEHLER: jq fehlt – ohne jq lassen sich die Stile nicht prüfen"
  exit 1
fi

# ============ Stil-Dateien ============
for wurzel in ConfigRoot TokensRoot; do
  LC_ALL=C awk -v wurzel="$wurzel" -f "$ROOT/tests/config-schluessel.awk" "$CFG"/*.hpp >"$TMP/$wurzel"
done
assert_eq "hpp-Leser: kennt alle Typen" "0" "$(cat "$TMP/ConfigRoot" "$TMP/TokensRoot" | grep -c unbekannt)"
assert_eq "hpp-Leser: findet verschachtelte Schlüssel" "2" \
  "$(grep -cE '^(appearance\.font\.body\.small\.vaxes	object|bar\.clock\.showDate	boolean)$' "$TMP/ConfigRoot")"
# fremde <json> <schema>: Blätter der JSON-Datei, die es im Schema nicht (mit diesem Typ) gibt.
# shellcheck disable=SC2016 # $-Namen gehören jq
fremde() {
  jq -r 'def blatt(p): to_entries[] | (p + .key) as $k | .value
      | if type == "object" and length > 0 then blatt($k + ".")
        else "\($k)\t\(if type == "number" and floor == . then "integer" else type end)" end;
    blatt("")' "$1" | while IFS="$(printf '\t')" read -r k t; do
    grep -qxF "$k	$t" "$2" && continue
    [ "$t" = integer ] && grep -qxF "$k	number" "$2" && continue
    echo "$k ($t)"
  done
}
echo '{"bar":{"position":"top","persistent":1},"border":{"thickness":4.5}}' >"$TMP/falsch.json"
assert_eq "Schlüssel-Prüfung erkennt Falsches" "bar.position (string)|bar.persistent (integer)|border.thickness (number)|" \
  "$(fremde "$TMP/falsch.json" "$TMP/ConfigRoot" | tr '\n' '|')"
n=0
for f in "$A"/*.json; do
  n=$((n + 1))
  schema="$TMP/ConfigRoot"
  [ "${f##*/}" = shell-tokens.json ] && schema="$TMP/TokensRoot"
  jq -e 'type == "object"' "$f" >/dev/null 2>&1
  assert_eq "${f##*/}: gültiges JSON" "0" "$?"
  assert_eq "${f##*/}: jeder Schlüssel existiert mit passendem Typ" "" "$(fremde "$f" "$schema")"
done
assert_eq "fünf JSON-Dateien" "5" "$n"
assert_eq "Kurven: 6 Zahlen je Abschnitt, Ende 1,1, kein Überschwingen" "true" \
  "$(jq '[.appearance.curves[] | length % 6 == 0 and .[-2:] == [1, 1] and all(. >= 0 and . <= 1)] | length > 0 and all' "$A/shell-tokens.json")"
assert_eq "Schrift: überall Inter, keine ROND-Achse" "true" \
  "$(jq '.appearance.font | (.clock == "Inter" and .workspaces == "Inter") and
    ([.headline, .title, .body, .label] | all(.family == "Inter" and .large.vaxes == {} and .medium.vaxes == {} and .small.vaxes == {}))' "$A/shell.json")"

# hypr-vars.lua: nur Namen aus Caelestias variables.lua
BEKANNT=" blurEnabled blurSpecialWs blurPopups blurInputMethods blurSize blurPasses blurXray shadowEnabled shadowRange shadowRenderPower shadowColour workspaceGaps windowGapsIn windowGapsOut singleWindowGapsOut windowOpacity windowRounding windowRoundingPower windowBorderSize activeWindowBorderColour inactiveWindowBorderColour "
fremd=""
while IFS= read -r v; do
  case "$BEKANNT" in *" $v "*) ;; *) fremd="$fremd $v" ;; esac
done < <(sed -n 's/^ \{4,\}\([A-Za-z]*\) *= [^{]*$/\1/p' "$A/hypr-vars.lua")
assert_eq "hypr-vars.lua: nur Variablen, die Caelestia kennt" "" "$fremd"
assert_eq "hypr-vars.lua: eine Stufen-Zeile für orchard-style" "1" "$(grep -c '^local leistung = "normal"' "$A/hypr-vars.lua")"
LUA="$(command -v lua || command -v luajit || true)"
lua_wert() { # lua_wert <datei> <name>
  "$LUA" -e 'print(dofile(arg[1])[arg[2]])' "$@" 2>/dev/null || "$LUA" - "$@" <<<'print(dofile(arg[1])[arg[2]])'
}

# Farbschema
grep -v '^#' "$ROOT/tests/farbschema-schluessel.txt" | sort >"$TMP/soll"
for m in dark light; do
  f="$A/schemes/$m.txt"
  assert_eq "$m.txt: Format: name hex (sonst bricht die CLI ab)" "0" "$(grep -cvE '^[A-Za-z0-9_]+ [0-9a-fA-F]{6}$' "$f")"
  assert_eq "$m.txt: genau Caelestias Schlüssel" "" "$(cut -d' ' -f1 "$f" | sort | diff "$TMP/soll" - | grep '^[<>]')"
  assert_eq "$m.txt: Kontrast onX auf X mindestens 4.5:1" "20 Paare" "$(LC_ALL=C awk '
    function ziffer(c) { return index("0123456789abcdef", tolower(c)) - 1 }
    function kanal(h, i,   v) { v = (ziffer(substr(h, i, 1)) * 16 + ziffer(substr(h, i + 1, 1))) / 255
      return v <= 0.04045 ? v / 12.92 : exp(2.4 * log((v + 0.055) / 1.055)) }
    function hell(h) { return 0.2126 * kanal(h, 1) + 0.7152 * kanal(h, 3) + 0.0722 * kanal(h, 5) }
    { F[$1] = $2 }
    function pruefe(a, b,   x, y, k) { x = hell(F[a]); y = hell(F[b]); k = x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05)
      if (k < 4.5) printf "%s/%s %.2f; ", a, b, k }
    END {
      for (a in F) if (a ~ /^on[A-Z]/) {
        b = tolower(substr(a, 3, 1)) substr(a, 4)
        if (!(b in F)) sub(/Variant$/, "", b)
        if (!(b in F)) { printf "%s ohne Gegenstück; ", a; continue }
        n++; pruefe(a, b)
      }
      n++; pruefe("inverseOnSurface", "inverseSurface")
      pruefe("onSurface", "surfaceContainerHighest"); pruefe("onSurfaceVariant", "surfaceContainerHighest")
      print n " Paare" }' "$f")"
done

# ============ orchard-style ============
STUBS="$TMP/stubs"
mkdir -p "$STUBS"
cat >"$STUBS/caelestia" <<'S'
#!/bin/sh
echo "caelestia $* | $(jq -r '.name + " " + .mode' "$HOME/.local/state/caelestia/scheme.json" 2>/dev/null)" >>"$STUB_LOG"
exit "${STUB_CAELESTIA_RC:-0}"
S
cat >"$STUBS/hyprctl" <<'S'
#!/bin/sh
echo "hyprctl $*" >>"$STUB_LOG"
S
cat >"$STUBS/id" <<'S'
#!/bin/sh
if [ "$1" = -u ]; then echo "${STUB_UID:-1000}"; else /usr/bin/id "$@"; fi
S
chmod +x "$STUBS"/*

stil() { # stil <home> <args…>; setzt OUT und RC
  local h="$1"
  shift
  OUT="$(env -u ORCHARD_REPO -u ORCHARD_HOME -u XDG_CONFIG_HOME -u XDG_STATE_HOME HOME="$h" PATH="$STUBS:$PATH" STUB_LOG="$h.log" \
    HYPRLAND_INSTANCE_SIGNATURE=test perl -e 'alarm 60; exec @ARGV' bash "$STYLE" "$@" 2>&1 </dev/null)"
  RC=$?
}
has() { case "$1" in *"$2"*) echo ja ;; *) echo nein ;; esac; }
# Alles im Home außer der Ablage für eigene Änderungen und der Abwahl-Marke.
stand() {
  (cd "$1" && find . \( -path ./.local/share/orchard-dots-backup -o -path ./.local/share/orchard-style \) -prune -o \( -type f -o -type l \) -print |
    LC_ALL=C sort | while IFS= read -r f; do
    if [ -L "$f" ]; then echo "$f -> $(readlink "$f")"; else echo "$f $(cksum <"$f")"; fi
  done)
}
C=".config/caelestia"
S=".local/state/caelestia/scheme.json"
neu() { # neues Home mit eigenen Einstellungen (Formatierung absichtlich schief)
  H="$TMP/$1"
  mkdir -p "$H/$C" "$H/.local/state/caelestia" "$H/.config/hypr"
  printf '{"bar" : {"persistent":false,"clock":{"showIcon":false}},\n  "appearance":{"font":{"body":{"family":"Meine","small":{"size":9,"vaxes":{"ROND":80}}}}},"fremd":[1,2]}' >"$H/$C/shell.json"
  printf 'return {}\n' >"$H/$C/hypr-vars.lua"
  printf '{"name": "gruvbox", "flavour": "hard", "mode": "light", "variant": "vibrant", "colours": {"primary": "123456"}}' >"$H/$S"
  echo hypr >"$H/.config/hypr/hyprland.lua"
}
wert() { jq -c "$2" "$H/$C/$1" 2>/dev/null; }

# --- Aufruf ---
neu aufruf
vorher="$(stand "$H")"
STUB_UID=0 stil "$H" apple
assert_eq "root: Exit 1" "1" "$RC"
stil "$H"
assert_eq "ohne Stil: Exit 2" "2" "$RC"
stil "$H" gibtsnicht
assert_eq "unbekannter Stil: Exit 2" "2" "$RC"
stil "$H" ../apple
assert_eq "Stil mit Pfad: Exit 2" "2" "$RC"
stil "$H" apple --leistung turbo
assert_eq "unbekannte Stufe: Exit 2" "2" "$RC"
stil "$H" apple --leistung
assert_eq "Stufe fehlt: Exit 2" "2" "$RC"
stil "$H" apple --hell --dunkel
assert_eq "hell und dunkel: Exit 2" "2" "$RC"
stil "$H" --liste
assert_eq "--liste: Exit 0, nennt apple und standard" "0 ja ja" "$RC $(has "$OUT" apple) $(has "$OUT" standard)"
stil "$H" --list
assert_eq "--list: geht auch" "0 ja" "$RC $(has "$OUT" apple)"
stil "$H" standard
assert_eq "standard ohne Stil: Exit 0" "0" "$RC"
stil "$H" apple --dry-run
assert_eq "--dry-run: Exit 0 mit Meldung" "0 ja" "$RC $(has "$OUT" "Probelauf – nichts geändert")"
assert_eq "all das ändert nichts" "$vorher" "$(stand "$H")"
assert_not_file "$H/.local/share"
assert_eq "all das ruft weder caelestia noch hyprctl" "nein" "$([ -e "$H.log" ] && echo ja || echo nein)"

# --- apple: zusammenführen ---
stil "$H" apple
assert_eq "apple: Exit 0" "0" "$RC"
assert_eq "apple: fremde Schlüssel bleiben" '[false,false,[1,2],9]' \
  "$(wert shell.json '[.bar.persistent,.bar.clock.showIcon,.fremd,.appearance.font.body.small.size]')"
assert_eq "apple: Stil gesetzt, vaxes ersetzt statt gemischt" '["Inter",{},true,0.8,true]' \
  "$(wert shell.json '[.appearance.font.body.family,.appearance.font.body.small.vaxes,.bar.clock.showDate,.appearance.anim.durations.scale,.appearance.transparency.enabled]')"
assert_eq "apple: shell-tokens.json angelegt" "$(jq -cS . "$A/shell-tokens.json")" "$(jq -cS . "$H/$C/shell-tokens.json")"
assert_eq "apple: hypr-vars.lua eingesetzt" "0" "$(cmp -s "$A/hypr-vars.lua" "$H/$C/hypr-vars.lua"; echo $?)"
assert_eq "apple: Hyprland neu geladen" "1" "$(grep -c '^hyprctl reload' "$H.log")"
assert_eq "apple: ~/.config/hypr unberührt" "hyprland.lua hypr" "$(ls "$H/.config/hypr") $(cat "$H/.config/hypr/hyprland.lua")"
# Farben: Der Name ist der volle Ordner, damit die CLI die Dateien ohne root findet.
SCH="$H/.local/share/orchard-style/schemes/apple"
assert_eq "Farben: Name, Modus vom Nutzer, Variante" "$SCH default light vibrant" "$(jq -r '"\(.name) \(.flavour) \(.mode) \(.variant)"' "$H/$S")"
assert_eq "Farben: alle Werte aus light.txt" "$(tr ' ' '=' <"$A/schemes/light.txt")" "$(jq -r '.colours | to_entries[] | "\(.key)=\(.value)"' "$H/$S")"
assert_eq "Farben: Schema liegt, wo die CLI es sucht" "dark.txt light.txt" "$(find "$SCH/default" -type f | sed 's|.*/||' | sort | tr '\n' ' ' | sed 's/ $//')"
assert_eq "Farben: CLI verteilt sie (gleicher Modus, also kein Neuschreiben)" "caelestia scheme set -m light | $SCH light" "$(grep caelestia "$H.log")"
# Den Modus schaltet man auch in der Shell um; ohne Angabe bleibt er.
stil "$H" apple --dunkel
assert_eq "--dunkel" "dark 0a84ff" "$(jq -r '"\(.mode) \(.colours.primary)"' "$H/$S")"
stil "$H" apple --light
assert_eq "--light" "light" "$(jq -r .mode "$H/$S")"
assert_eq "keine Reste von Zwischendateien" "" "$(find "$H" -name '*.neu.*')"

# --- standard: byte-genau, auch nach mehrmals apple ---
stil "$H" standard
assert_eq "standard: Exit 0" "0" "$RC"
assert_eq "standard: byte-genau der Stand davor" "$vorher" "$(stand "$H")"
assert_eq "standard: CLI verteilt die alten Farben" "caelestia scheme set -m light | gruvbox light" "$(grep caelestia "$H.log" | tail -n1)"
assert_eq "standard: ohne eigene Änderungen keine Ablage" "nein" "$([ -e "$H/.local/share/orchard-dots-backup" ] && echo ja || echo nein)"
assert_not_file "$SCH"

# --- Dateien, die es nicht gab, verschwinden wieder ---
H="$TMP/leer"
mkdir -p "$H"
stil "$H" apple
assert_eq "leeres Home: Exit 0, dunkel ist Standard" "0 dark" "$RC $(jq -r .mode "$H/$S")"
stil "$H" apple
stil "$H" default
assert_eq "leeres Home: default räumt alles weg" "" "$(stand "$H")"
assert_eq "leeres Home: CLI bekommt vorher Caelestias Schema" "1" "$(grep -c '^caelestia scheme set -n caelestia' "$H.log")"

# --- eigene Änderungen nach apple: standard legt sie zur Seite ---
neu danach
vorher="$(stand "$H")"
stil "$H" apple
jq '.danach = 1' "$H/$C/shell.json" >"$H/x" && mv "$H/x" "$H/$C/shell.json"
stil "$H" standard
assert_eq "Änderung nach apple: Stand davor zurück" "$vorher" "$(stand "$H")"
assert_eq "Änderung nach apple: liegt in der Ablage" "1" "$(cat "$H"/.local/share/orchard-dots-backup/stil-*/shell.json | jq .danach)"
assert_eq "Änderung nach apple: Ablage nur für den Nutzer lesbar" "2" "$(find "$H/.local/share/orchard-dots-backup" -maxdepth 1 -type d -perm 700 | wc -l | tr -d ' ')"
assert_eq "Änderung nach apple: Ablage wird genannt" "ja" "$(has "$OUT" "orchard-dots-backup/stil-")"

# --- eigene Änderung, dann noch einmal apple: nichts geht still verloren ---
neu zweimal
vorher="$(stand "$H")"
stil "$H" apple
jq '.danach = 1 | .appearance.font.clock = "Meine"' "$H/$C/shell.json" >"$H/x" && mv "$H/x" "$H/$C/shell.json"
stil "$H" apple --leistung sparsam
stil "$H" apple --dunkel
assert_eq "zweimal apple: eigener Schlüssel bleibt, Stil gilt" '[1,"Inter"]' "$(wert shell.json '[.danach,.appearance.font.clock]')"
stil "$H" standard
assert_eq "zweimal apple: Stand davor zurück" "0 $vorher" "$RC $(stand "$H")"
AB="$(echo "$H"/.local/share/orchard-dots-backup/stil-*)"
assert_eq "zweimal apple: letzte Fassung in der Ablage" "1" "$(jq .danach "$AB/shell.json" 2>/dev/null)"
assert_eq "zweimal apple: auch der vom Stil überschriebene Wert" "Meine" "$(jq -r .appearance.font.clock "$AB/shell.json.1" 2>/dev/null)"
assert_eq "zweimal apple: Ablage genannt, nur Geändertes darin" "ja shell.json shell.json.1" "$(has "$OUT" "$AB: shell.json") $(cd "$AB" 2>/dev/null && echo *)"

# --- unterbrochen: gilt nicht als aktiv, der zweite Lauf vollendet ---
neu unterbrochen
vorher="$(stand "$H")"
chmod 555 "$H/.local/state/caelestia"
stil "$H" apple
chmod 755 "$H/.local/state/caelestia"
assert_eq "unterbrochen: Exit 1, shell.json schon geschrieben" "1 Inter" "$RC $(wert shell.json .appearance.font.clock | tr -d '"')"
assert_eq "unterbrochen: nicht als aktiv gemerkt" "nein" "$([ -e "$H/$C/.orchard-stil/stil" ] && echo ja || echo nein)"
stil "$H" apple
assert_eq "unterbrochen: zweiter Lauf vollendet" "0 apple apple" "$RC $(cat "$H/$C/.orchard-stil/stil") $(basename "$(jq -r .name "$H/$S")")"
stil "$H" standard
assert_eq "unterbrochen: Sicherung war noch das Original" "$vorher" "$(stand "$H")"
assert_eq "unterbrochen: keine Ablage, nichts Eigenes" "nein" "$([ -e "$H/.local/share/orchard-dots-backup" ] && echo ja || echo nein)"
stil "$H" apple
chmod 555 "$H/.local/state/caelestia"
stil "$H" apple --dunkel
chmod 755 "$H/.local/state/caelestia"
assert_eq "Wechsel unterbrochen: auch nicht mehr aktiv" "1 nein" "$RC $([ -e "$H/$C/.orchard-stil/stil" ] && echo ja || echo nein)"

# --- Ablage scheitert: kein leerer Ordner, nichts geändert ---
neu ablage
stil "$H" apple
echo '{"neu":1}' >"$H/$C/shell.json"
chmod 000 "$H/$C/shell.json"
stil "$H" standard
chmod 644 "$H/$C/shell.json"
assert_eq "Ablage scheitert: Exit 1, Stil bleibt" "1 apple" "$RC $(cat "$H/$C/.orchard-stil/stil")"
assert_eq "Ablage scheitert: kein stil-Ordner bleibt" "" "$(find "$H/.local/share/orchard-dots-backup" -name 'stil-*' 2>/dev/null)"

# --- Symlink (z. B. aus einer eigenen Dotfiles-Verwaltung) ---
neu link
mv "$H/$C/shell.json" "$H/echt.json"
ln -s ../../echt.json "$H/$C/shell.json"
vorher="$(stand "$H")"
stil "$H" apple
assert_eq "Link: Linkziel bleibt unberührt" "$(printf '%s\n' "$vorher" | grep '^./echt.json')" "$(stand "$H" | grep '^./echt.json')"
assert_eq "Link: eigene Werte übernommen" "[1,2]" "$(wert shell.json .fremd)"
stil "$H" standard
assert_eq "Link: kommt zurück" "$vorher" "$(stand "$H")"

# --- Rechte: eine private shell.json wird nicht für andere lesbar ---
neu rechte
chmod 600 "$H/$C/shell.json"
stil "$H" apple
assert_eq "Rechte bleiben (Datei und Merkordner)" "-rw------- -rw------- -rw-------" \
  "$(for f in "$H/$C/shell.json" "$H/$C/.orchard-stil/vorher/shell.json" "$H/$C/.orchard-stil/geschrieben/shell.json"; do find "$f" -exec ls -l {} \; | cut -c1-10; done | tr '\n' ' ' | sed 's/ $//')"

# --- kaputtes JSON → nichts geändert ---
for fall in 'shell.json|{"a":' 'shell.json|[1]' 'shell-tokens.json|{"a":1} {"b":2}'; do
  neu "kaputt-$((PASSES))"
  printf '%s' "${fall#*|}" >"$H/$C/${fall%%|*}"
  vorher="$(stand "$H")"
  stil "$H" apple
  assert_eq "kaputt ($fall): Exit 1, Datei genannt" "1 ja" "$RC $(has "$OUT" "${fall%%|*}")"
  assert_eq "kaputt ($fall): nichts geändert" "$vorher nein" "$(stand "$H") $([ -e "$H/.local/share" ] && echo ja || echo nein)"
done
neu leerdatei
: >"$H/$C/shell.json"
stil "$H" apple
assert_eq "leere shell.json zählt als {}" "0 Inter" "$RC $(wert shell.json .appearance.font.clock | tr -d '"')"

# --- hypr-vars.lua ---
neu eigen
printf 'return { terminal = "kitty" }\n' >"$H/$C/hypr-vars.lua"
stil "$H" apple
assert_eq "eigene hypr-vars.lua bleibt" '0 return { terminal = "kitty" }' "$RC $(cat "$H/$C/hypr-vars.lua")"
assert_eq "eigene hypr-vars.lua: Leistung gilt nur in der Shell" "ja" "$(has "$OUT" "Leistung normal nur in der Shell")"
assert_eq "eigene hypr-vars.lua: Hinweis auf die Vorlage" "ja" "$(has "$OUT" "$A/hypr-vars.lua")"
printf 'return { terminal = "foot" }\n' >"$H/$C/hypr-vars.lua"
stil "$H" standard
assert_eq "eigene hypr-vars.lua: standard fasst sie auch nicht an" 'return { terminal = "foot" }' "$(cat "$H/$C/hypr-vars.lua")"
neu overlay
cp "$ROOT/overlay/caelestia/hypr-vars.lua" "$H/$C/hypr-vars.lua"
stil "$H" apple
assert_eq "hypr-vars.lua aus dem Overlay wird ersetzt" "1" "$(grep -c windowRounding "$H/$C/hypr-vars.lua" | sed 's/[1-9].*/1/')"
neu overlay-frueher # Startdatei einer früheren Orchard-Version, vom Nutzer nicht geändert
printf '%s\n' "-- Orchard: eigene Hyprland-Variablen für Caelestia (Startpunkt für Etappe 3)." \
  "-- Hier Werte eintragen, die Caelestias Standard überschreiben sollen." "return {}" >"$H/$C/hypr-vars.lua"
stil "$H" apple
assert_eq "frühere Fassung aus dem Overlay wird ersetzt" "0" "$(cmp -s "$A/hypr-vars.lua" "$H/$C/hypr-vars.lua"; echo $?)"
assert_eq "Overlay nennt keine internen Etappen" "" "$(grep -l Etappe "$ROOT"/overlay/caelestia/*)"
echo "-- von mir" >>"$H/$C/hypr-vars.lua"
stil "$H" apple --leistung sparsam
assert_eq "angepasste Orchard-hypr-vars.lua bleibt" "-- von mir" "$(tail -n1 "$H/$C/hypr-vars.lua")"
assert_eq "angepasst: sagt, welche Zeile zu ändern ist" "ja ja" "$(has "$OUT" 'local leistung = "sparsam"') $(has "$OUT" "Leistung sparsam nur in der Shell")"
stil "$H" apple --leistung normal
assert_eq "angepasst, Zeile passt schon: keine Einschränkung" "nein nein" "$(has "$OUT" 'local leistung =') $(has "$OUT" "nur in der Shell")"

# --- Leistungsstufen ---
neu stufen
pruefe_stufe() { # <stufe> <glas,basis,dauer> <blur,durchgänge,schatten>
  assert_eq "Stufe $1: shell.json" "$2" "$(wert shell.json '[.appearance.transparency.enabled,.appearance.transparency.base,.appearance.anim.durations.scale]')"
  assert_eq "Stufe $1: Zeile in hypr-vars.lua" "1" "$(grep -c "^local leistung = \"$1\"" "$H/$C/hypr-vars.lua")"
  if [ -n "$LUA" ]; then
    assert_eq "Stufe $1: Werte für Hyprland" "$3" "$(for v in blurEnabled blurPasses shadowEnabled; do lua_wert "$H/$C/hypr-vars.lua" "$v"; done | tr '\n' ' ' | sed 's/ $//')"
  fi
}
[ -n "$LUA" ] || echo "Hinweis: lua nicht installiert – Werte aus hypr-vars.lua nicht ausgeführt"
stil "$H" apple --leistung sparsam
pruefe_stufe sparsam '[false,0.85,0.5]' "false nil false"
stil "$H" apple --hell
pruefe_stufe sparsam '[false,0.85,0.5]' "false nil false" # ohne Angabe bleibt die Stufe
stil "$H" apple --performance normal
pruefe_stufe normal '[true,0.85,0.8]' "true 2 true"
stil "$H" apple --performance high
pruefe_stufe schoen '[true,0.75,0.8]' "true 3 true"
stil "$H" apple --performance low
pruefe_stufe sparsam '[false,0.85,0.5]' "false nil false"
assert_eq "Stufe: Schlussmeldung ohne Einschränkung" "ja nein" "$(has "$OUT" "Leistung sparsam,") $(has "$OUT" "nur in der Shell")"
stil "$H" --liste
assert_eq "--liste zeigt, was aktiv ist" "ja" "$(has "$OUT" "aktiv, Leistung sparsam")"

# --- CLI scheitert: Farben stehen trotzdem, mit Hinweis ---
neu cli
STUB_CAELESTIA_RC=1 stil "$H" apple
assert_eq "CLI-Fehler: Exit 0 mit Hinweis" "0 ja" "$RC $(has "$OUT" "Hinweis:")"
assert_eq "CLI-Fehler: scheme.json steht" "$H/.local/share/orchard-style/schemes/apple" "$(jq -r .name "$H/$S")"

# --- CLI hängt (startet Browser und wartet): Zeitgrenze, falls es timeout gibt ---
ZEIT="$TMP/zeit"
mkdir -p "$ZEIT"
cat >"$ZEIT/timeout" <<'S'
#!/bin/sh
echo "timeout $*" >>"$STUB_LOG"
[ -z "${STUB_HAENGT:-}" ] || exit 124
while [ "$1" != caelestia ]; do shift; done
exec "$@"
S
chmod +x "$ZEIT/timeout"
neu zeit
STUBS="$ZEIT:$STUBS" stil "$H" apple
assert_eq "timeout: umschließt die CLI" "0 1 1 nein" "$RC $(grep -c '^timeout .*caelestia scheme set -m light$' "$H.log") $(grep -c '^caelestia' "$H.log") $(has "$OUT" "Hinweis:")"
STUB_HAENGT=1 STUBS="$ZEIT:$STUBS" stil "$H" apple
assert_eq "Zeit um: Exit 0, Hinweis mit Befehl, Stil aktiv" "0 ja ja apple" "$RC $(has "$OUT" "nicht fertig geworden") $(has "$OUT" "caelestia scheme set -m light") $(cat "$H/$C/.orchard-stil/stil")"
STUB_HAENGT=1 STUBS="$ZEIT:$STUBS" stil "$H" standard
assert_eq "Zeit um: standard läuft zu Ende" "0 gruvbox" "$RC $(jq -r .name "$H/$S")"

# --- Schreibfehler: keine halbe Sache ohne Meldung ---
neu schreibschutz
chmod 555 "$H/$C"
stil "$H" apple
chmod 755 "$H/$C"
assert_eq "Ordner schreibgeschützt: Exit 1 mit Meldung" "1 ja" "$RC $(has "$OUT" "Fehler:")"

# --- Englisch ---
neu en
ORCHARD_LANG=en stil "$H" apple
assert_eq "en: Meldung" "ja" "$(has "$OUT" "Style apple is active")"

neu en-probe
for paar in "low sparsam" "normal normal" "high schoen"; do
  ORCHARD_LANG=en stil "$H" apple --performance "${paar% *}" --dry-run
  assert_eq "en: --dry-run nennt ${paar% *}" "ja" "$(has "$OUT" "Style apple, performance ${paar% *}, colours")"
  stil "$H" apple --leistung "${paar#* }" --dry-run
  assert_eq "de: --dry-run nennt ${paar#* }" "ja" "$(has "$OUT" "Stil apple, Leistung ${paar#* }, Farben")"
done

finish
