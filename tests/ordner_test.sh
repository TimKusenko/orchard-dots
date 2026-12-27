#!/usr/bin/env bash
# Prüft bin/orchard-ordner und dass Musik, Fotos, Notizen und Dateien dieselben Ordner sehen.
# Alles in einem Temp-Heim, nichts im echten persönlichen Ordner.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
O="$ROOT/bin/orchard-ordner"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

assert_eq "orchard-ordner ist ausführbar" "ja" "$([ -x "$O" ] && echo ja)"
neu() { rm -rf "$TMP/h"; mkdir -p "$TMP/h/.config"; }
ord() { HOME="$TMP/h" XDG_CONFIG_HOME="$TMP/h/.config" python3 "$O" "$@"; }

# Nichts da, deutsch: deutscher Name, und erst --anlegen legt ihn an.
neu
assert_eq "leer, deutsch → Musik" "$TMP/h/Musik" "$(ord MUSIC)"
assert_eq "ohne --anlegen nichts angelegt" "nein" "$([ -d "$TMP/h/Musik" ] && echo ja || echo nein)"
ord PICTURES --anlegen >/dev/null
assert_eq "--anlegen legt Bilder an" "ja" "$([ -d "$TMP/h/Bilder" ] && echo ja)"
assert_eq "kein englischer Ordner angelegt" "nein" "$([ -d "$TMP/h/Pictures" ] && echo ja || echo nein)"
assert_eq "leer, englisch → Documents" "$TMP/h/Documents" "$(ORCHARD_LANG=en HOME="$TMP/h" XDG_CONFIG_HOME="$TMP/h/.config" python3 "$O" DOCUMENTS)"

# Vorhandenes zählt: deutsch vor englisch, englisch nur, wenn es nur ihn gibt.
neu
mkdir -p "$TMP/h/Music"
assert_eq "nur ~/Music da → Music" "$TMP/h/Music" "$(ord MUSIC)"
mkdir -p "$TMP/h/Musik"
assert_eq "beide da → Musik" "$TMP/h/Musik" "$(ord MUSIC)"

# user-dirs gewinnt; ein abgeschalteter Eintrag (= Heim) und ein fehlender englischer nicht.
neu
mkdir -p "$TMP/h/Fotos" "$TMP/h/Bilder"
# shellcheck disable=SC2016 # $HOME steht so in user-dirs.dirs
printf 'XDG_PICTURES_DIR="$HOME/Fotos"\nXDG_MUSIC_DIR="$HOME/"\nXDG_DOCUMENTS_DIR="$HOME/Documents"\n' >"$TMP/h/.config/user-dirs.dirs"
assert_eq "user-dirs → Fotos" "$TMP/h/Fotos" "$(ord PICTURES)"
assert_eq "abgeschaltet → Name nach Sprache" "$TMP/h/Musik" "$(ord MUSIC)"
assert_eq "englischer Eintrag fehlt, deutsch → Dokumente" "$TMP/h/Dokumente" "$(ord DOCUMENTS --anlegen)"
assert_eq "dabei kein ~/Documents angelegt" "nein" "$([ -d "$TMP/h/Documents" ] && echo ja || echo nein)"
assert_eq "falsche Art → Fehlercode 2" "2" "$(ord NIX 2>/dev/null; echo $?)"

# Die Helfer benutzen dieselbe Stelle.
neu
mkdir -p "$TMP/h/Bilder" "$TMP/h/Musik"
aus="$(HOME="$TMP/h" XDG_CONFIG_HOME="$TMP/h/.config" python3 - "$ROOT/bin" <<'PY'
import importlib.machinery, importlib.util, os, sys
def lade(name):
    p = os.path.join(sys.argv[1], name)
    l = importlib.machinery.SourceFileLoader(name.replace("-", "_"), p)
    m = importlib.util.module_from_spec(importlib.util.spec_from_loader(l.name, l))
    l.exec_module(m)
    return m
f = lade("orchard-fotos")
n = lade("orchard-notizen")
print(f.bilderordner(""), f.bilderordner("~/Pictures"), n.notizordner(""), sep="|")
PY
)"
assert_eq "Fotos und Notizen: deutsche Ordner" "$TMP/h/Bilder|$TMP/h/Bilder|$TMP/h/Dokumente/Notizen" "$aus"
mkdir -p "$TMP/h/Documents/Notizen"
aus="$(HOME="$TMP/h" XDG_CONFIG_HOME="$TMP/h/.config" python3 -c '
import importlib.machinery, importlib.util, sys
l = importlib.machinery.SourceFileLoader("n", sys.argv[1])
m = importlib.util.module_from_spec(importlib.util.spec_from_loader("n", l)); l.exec_module(m)
print(m.notizordner(""))' "$ROOT/bin/orchard-notizen")"
assert_eq "alte Notizen in ~/Documents/Notizen bleiben" "$TMP/h/Documents/Notizen" "$aus"
# Ab Werk leer: dann zeigen Einstellungen und Programme denselben System-Ordner (nicht „~/Documents“ gegen „~/Dokumente“).
assert_eq "Notiz- und Fotoordner ab Werk leer" "|" "$(python3 -c 'import json,sys;d=json.load(open(sys.argv[1]));print(d["notizen"]["ordner"]+"|"+d["fotos"]["ordner"])' "$ROOT/orchard/standard.json")"
assert_eq "Musik benutzt orchard-ordner" "1" "$(grep -c 'ordner_modul().standardordner("MUSIC")' "$ROOT/bin/orchard-musik")"
assert_eq "Dateien benutzt orchard-ordner" "1" "$(grep -c 'ordner_modul().kandidaten' "$ROOT/bin/orchard-dateien")"
finish
