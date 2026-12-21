#!/usr/bin/env bash
# Prüft orchard-klang ohne PipeWire: Liedtext-Quellen, Netz nur mit Erlaubnis, Equalizer-Werte.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
T="$(mktemp -d)"
trap 'rm -rf "$T"' EXIT
mkdir -p "$T/heim/Music/a" "$T/bin"
# curl-Attrappe: merkt sich jeden Aufruf und liefert einen Liedtext.
printf '#!/bin/sh\necho "$*" >>"%s/curl"\necho '"'"'{"syncedLyrics":"[00:01.00]Aus dem Netz"}'"'"'\n' "$T" >"$T/bin/curl"
chmod +x "$T/bin/curl"
k() { HOME="$T/heim" XDG_STATE_HOME="$T/zustand" PATH="$T/bin:$PATH" python3 "$ROOT/bin/orchard-klang" "$@"; }
feld() { python3 -c 'import json,sys; o=json.loads(sys.stdin.read()); print(eval(sys.argv[1]))' "$1"; }

printf '[ti:x]\n[00:02.50]Zwei\n[00:01.00][00:03.00]Eins und drei\n' >"$T/heim/Music/a/Lied.lrc"
r="$(echo '{"titel":"Lied","kuenstler":"K","datei":"file://'"$T"'/heim/Music/a/Lied.mp3","netz":false}' | k liedtext)"
assert_eq "lrc neben der Datei" "datei" "$(echo "$r" | feld 'o["quelle"]')"
assert_eq "Zeilen sortiert, doppelte Marken" "[[1.0, 'Eins und drei'], [2.5, 'Zwei'], [3.0, 'Eins und drei']]" "$(echo "$r" | feld 'o["zeilen"]')"
r="$(echo '{"titel":"Neu","kuenstler":"K","netz":false}' | k liedtext)"
assert_eq "ohne Erlaubnis nichts" "0" "$(echo "$r" | feld 'len(o["zeilen"])')"
assert_eq "ohne Erlaubnis kein Netz" "nein" "$([ -e "$T/curl" ] && echo ja || echo nein)"
r="$(echo '{"titel":"Neu","kuenstler":"K","laenge":180,"netz":true}' | k liedtext)"
assert_eq "mit Erlaubnis aus dem Netz" "netz" "$(echo "$r" | feld 'o["quelle"]')"
assert_eq "nur https zu lrclib" "1" "$(grep -c 'proto =https.*https://lrclib.net/api/get?track_name=Neu&artist_name=K&duration=180' "$T/curl")"
n=0
for l in '"x"' 1e999 1e300 -5 null '[1]'; do
  n=$((n + 1))
  r="$(echo '{"titel":"Lang'"$n"'","kuenstler":"K","laenge":'"$l"',"netz":true}' | k liedtext 2>&1)"
  assert_eq "unsinnige Länge $l: trotzdem eine Antwort" "netz" "$(echo "$r" | feld 'o["quelle"]')"
done
assert_eq "unsinnige Längen gehen nicht mit hinaus" "0" "$(grep 'track_name=Lang' "$T/curl" | grep -c duration)"
r="$(echo '{"titel":"Neu","kuenstler":"K","netz":true}' | k liedtext)"
assert_eq "danach aus dem Zwischenspeicher" "puffer" "$(echo "$r" | feld 'o["quelle"]')"
printf 'Ohne Zeit\nzweite\n' >"$T/eigen.txt"
r="$(echo '{"titel":"Neu","kuenstler":"K","eigene":"'"$T"'/eigen.txt"}' | k liedtext)"
assert_eq "eigene Datei gilt zuerst" "eigene false" "$(echo "$r" | feld 'o["quelle"]+" "+str(o["synchron"]).lower()')"
assert_eq "lrc-Dateien gefunden" "Lied" "$(k lrc-dateien | feld 'o["name"]')"

# Equalizer: Anhebung wird vorher abgesenkt, Werte begrenzt, Balance und Mono.
w() { python3 - "$ROOT/bin/orchard-klang" "$1" <<'P'
import importlib.machinery, importlib.util, json, sys
l = importlib.machinery.SourceFileLoader("k", sys.argv[1]); m = importlib.util.module_from_spec(importlib.util.spec_from_loader("k", l)); l.exec_module(m)
p = m.werte(m.sauber(json.loads(sys.argv[2])))
print(round(p["l1:Gain"], 1), round(p["ml:Gain 1"], 3), round(p["ml:Gain 2"], 3), round(p["mr:Gain 2"], 3))
P
}
assert_eq "flach" "0.0 1.0 0.0 1.0" "$(w '{}')"
assert_eq "Grenze 12 dB, Vorabsenkung" "12.0 0.251 0.0 0.251" "$(w '{"baender":[0,40]}')"
assert_eq "Balance links" "0.0 1.0 0.0 0.0" "$(w '{"balance":-1}')"
assert_eq "Mono" "0.0 0.5 0.5 0.5" "$(w '{"mono":true}')"
assert_eq "Unsinn wird flach" "0.0 1.0 0.0 1.0" "$(w '{"baender":"x","balance":"y"}')"
finish
