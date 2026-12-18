#!/usr/bin/env bash
# Prüft home/.local/bin/orchard-wallpapers gegen ein Fake-Release mit file://-URLs.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
SCRIPT="$ROOT/home/.local/bin/orchard-wallpapers"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

sha_of() {
  if command -v sha256sum >/dev/null 2>&1; then
    sha256sum "$1" | cut -d' ' -f1
  else
    shasum -a 256 "$1" | cut -d' ' -f1
  fi
}

# --- Fixture: Tar mit 3 Bildern, einem Fremdtyp und einem ../-Eintrag --------
FX="$TMP/fx"
mkdir -p "$FX/sub/inhalt/tief" "$FX/rel"
echo "jpg-a" >"$FX/sub/inhalt/a.jpg"
echo "png-b" >"$FX/sub/inhalt/tief/b.PNG"
echo "jpg-c" >"$FX/sub/inhalt/c.jpg"
echo "kein bild" >"$FX/sub/inhalt/liesmich.txt"
echo "boese" >"$FX/sub/boese.jpg"
ln -s /etc/hosts "$FX/sub/inhalt/link.jpg"
mkdir -p "$FX/abs"
echo "absolut" >"$FX/abs/abs.jpg"
# -P behält das ".." im Eintragsnamen (bsdtar und GNU tar)
(cd "$FX/sub/inhalt" && tar -czPf "$FX/rel/wallpapers.tar.gz" ./a.jpg tief/b.PNG c.jpg liesmich.txt link.jpg ../boese.jpg "$FX/abs/abs.jpg")
tar -tzPf "$FX/rel/wallpapers.tar.gz" | grep -q '\.\./boese.jpg' || echo "WARNUNG: Fixture ohne ../-Eintrag"

make_release() { # make_release <dir> <sha> [size]
  local d="$1" sha="$2"
  mkdir -p "$d"
  cp "$FX/rel/wallpapers.tar.gz" "$d/wallpapers.tar.gz"
  echo "a.jpg" >"$d/manifest.txt"
  printf '%s  wallpapers.tar.gz\n%s  manifest.txt\n' "$sha" "$(sha_of "$d/manifest.txt")" >"$d/SHA256SUMS"
  jq -n --arg b "file://$d" --arg sz "${3:-1000}" '{tag_name:"v-test",assets:[
    {name:"manifest.txt",browser_download_url:($b+"/manifest.txt")},
    {name:"SHA256SUMS",browser_download_url:($b+"/SHA256SUMS")},
    {name:"wallpapers.tar.gz",size:($sz|tonumber),browser_download_url:($b+"/wallpapers.tar.gz")}]}' >"$d/latest.json"
}

GOOD="$TMP/good"
make_release "$GOOD" "$(sha_of "$FX/rel/wallpapers.tar.gz")"
BAD="$TMP/bad"
make_release "$BAD" "0000000000000000000000000000000000000000000000000000000000000000"

# Eigenes ORCHARD_TMPDIR, damit Reste auffallen.
TT="$TMP/tmpdir"
mkdir -p "$TT"
run() { # run <api-dir> [args…]; setzt OUT und RC
  local api="$1"
  shift
  OUT="$(ORCHARD_TMPDIR="$TT" ORCHARD_WALLPAPER_API="file://$api/latest.json" bash "$SCRIPT" "$@" 2>&1)"
  RC=$?
}
count() { find "$1" -type f 2>/dev/null | wc -l | tr -d ' '; }

# --- Erster Lauf ---------------------------------------------------------
Z="$TMP/ziel/serp"
mkdir -p "$TMP/ziel"
echo "meins" >"$TMP/ziel/mein.jpg"
run "$GOOD" --ziel "$Z"
assert_eq "erster Lauf: Exit 0" "0" "$RC"
assert_file "$Z/a.jpg"
assert_file "$Z/b.PNG"
assert_file "$Z/c.jpg"
assert_not_file "$Z/liesmich.txt"
assert_not_file "$TMP/ziel/boese.jpg"
assert_not_file "$Z/boese.jpg"
assert_not_file "$Z/link.jpg"
assert_not_file "$Z/abs.jpg"
assert_eq "erster Lauf: nur 3 Dateien im Ziel" "3" "$(find "$Z" -mindepth 1 | wc -l | tr -d ' ')"
assert_not_file "$TMP/boese.jpg"
case "$OUT" in *"3 neue Bilder in $Z (insgesamt 3)."*) ok=ja ;; *) ok=nein ;; esac
assert_eq "erster Lauf: Meldung" "ja" "$ok"
assert_eq "erster Lauf: keine temporären Reste" "0" "$(find "$TT" -mindepth 1 | wc -l | tr -d ' ')"
assert_eq "erster Lauf: eigene Datei daneben bleibt" "meins" "$(cat "$TMP/ziel/mein.jpg")"

# --- Zweiter Lauf: nichts doppelt, Inhalt unverändert ---------------------
echo "geändert" >"$Z/a.jpg"
echo "mein eigenes" >"$Z/mein.jpg"
run "$GOOD" --ziel "$Z"
assert_eq "zweiter Lauf: Exit 0" "0" "$RC"
case "$OUT" in *"0 neue Bilder in $Z (insgesamt 4)."*) ok=ja ;; *) ok=nein ;; esac
assert_eq "zweiter Lauf: Meldung" "ja" "$ok"
assert_eq "zweiter Lauf: vorhandene Datei unverändert" "geändert" "$(cat "$Z/a.jpg")"
assert_eq "zweiter Lauf: eigenes Bild im Ziel bleibt" "mein eigenes" "$(cat "$Z/mein.jpg")"
assert_eq "zweiter Lauf: keine temporären Reste" "0" "$(find "$TT" -mindepth 1 | wc -l | tr -d ' ')"

# --- Falsche Prüfsumme -----------------------------------------------------
Z2="$TMP/ziel2"
run "$BAD" --ziel "$Z2"
assert_eq "falsche Prüfsumme: Exit 1" "1" "$RC"
assert_not_file "$Z2"
case "$OUT" in *"Prüfsumme"*) ok=ja ;; *) ok=nein ;; esac
assert_eq "falsche Prüfsumme: deutsche Meldung" "ja" "$ok"
assert_eq "falsche Prüfsumme: keine temporären Reste" "0" "$(find "$TT" -mindepth 1 | wc -l | tr -d ' ')"

# Bestehendes Ziel bleibt bei Fehler unverändert
Z3="$TMP/ziel3"
mkdir -p "$Z3"
echo "x" >"$Z3/alt.jpg"
run "$BAD" --ziel "$Z3"
assert_eq "falsche Prüfsumme (Ziel vorhanden): Exit 1" "1" "$RC"
assert_eq "falsche Prüfsumme (Ziel vorhanden): unverändert" "1" "$(count "$Z3")"

# --- Netz weg ---------------------------------------------------------------
Z4="$TMP/ziel4"
run "$TMP/gibtsnicht" --ziel "$Z4"
assert_eq "kein Netz: Exit 1" "1" "$RC"
assert_not_file "$Z4"
assert_eq "kein Netz: keine temporären Reste" "0" "$(find "$TT" -mindepth 1 | wc -l | tr -d ' ')"

# --- Archiv-Download schlägt fehl (HTTP/Datei fehlt) -------------------------
NOTAR="$TMP/notar"
make_release "$NOTAR" "$(sha_of "$FX/rel/wallpapers.tar.gz")"
rm "$NOTAR/wallpapers.tar.gz"
Z6="$TMP/ziel6"
run "$NOTAR" --ziel "$Z6"
assert_eq "Archiv fehlt: Exit 1" "1" "$RC"
assert_not_file "$Z6"
assert_eq "Archiv fehlt: keine temporären Reste" "0" "$(find "$TT" -mindepth 1 | wc -l | tr -d ' ')"

# --- Zu wenig Speicherplatz ---------------------------------------------------
HUGE="$TMP/huge"
make_release "$HUGE" "$(sha_of "$FX/rel/wallpapers.tar.gz")" 999999999999999
Z7="$TMP/ziel7"
run "$HUGE" --ziel "$Z7"
assert_eq "wenig Platz: Exit 1" "1" "$RC"
assert_not_file "$Z7"
case "$OUT" in *"Speicherplatz"*) ok=ja ;; *) ok=nein ;; esac
assert_eq "wenig Platz: Meldung" "ja" "$ok"

# --- API-Fehler nennt das Abfragelimit ------------------------------------------
run "$TMP/gibtsnicht" --ziel "$Z4"
case "$OUT" in *"Abfragelimit"*) ok=ja ;; *) ok=nein ;; esac
assert_eq "API-Fehler: Hinweis auf Abfragelimit" "ja" "$ok"

# --- Als root ---------------------------------------------------------------
FAKEBIN="$TMP/fakebin"
mkdir -p "$FAKEBIN"
printf '#!/bin/sh\necho 0\n' >"$FAKEBIN/id"
chmod +x "$FAKEBIN/id"
Z5="$TMP/ziel5"
OUT="$(PATH="$FAKEBIN:$PATH" ORCHARD_TMPDIR="$TT" ORCHARD_WALLPAPER_API="file://$GOOD/latest.json" bash "$SCRIPT" --ziel "$Z5" 2>&1)"
RC=$?
assert_eq "root: Exit 1" "1" "$RC"
assert_not_file "$Z5"
case "$OUT" in *"root"*) ok=ja ;; *) ok=nein ;; esac
assert_eq "root: Meldung" "ja" "$ok"

# --- Unbekannte Option ------------------------------------------------------
run "$GOOD" --quatsch
assert_eq "unbekannte Option: Exit 2" "2" "$RC"

# --- Englisch ------------------------------------------------------------
ORCHARD_LANG=en run "$GOOD" --ziel "$TMP/ziel-en"
assert_eq "en: Exit 0" "0" "$RC"
case "$OUT" in *"3 new images in $TMP/ziel-en (3 in total)."*) ok=ja ;; *) ok=nein ;; esac
assert_eq "en: Meldung" "ja" "$ok"
assert_eq "en: keine deutschen Reste" "" "$(printf '%s\n' "$OUT" | grep -E 'ä|ö|ü|ß|Ä|Ö|Ü|„|Bilder')"

# --- Englischer Name --target ---
run "$GOOD" --target "$TMP/ziel-target"
assert_eq "--target wie --ziel: Exit 0" "0" "$RC"
assert_file "$TMP/ziel-target/a.jpg"
run "$GOOD" --target
assert_eq "--target ohne Ordner: Exit 2" "2" "$RC"
for L in de en; do
  OUT="$(ORCHARD_LANG=$L bash "$SCRIPT" --help)"
  case "$OUT" in *--ziel*--target* | *--target*--ziel*) ok=ja ;; *) ok=nein ;; esac
  assert_eq "orchard-wallpapers --help ($L) nennt beide Namen" "ja" "$ok"
done

finish
