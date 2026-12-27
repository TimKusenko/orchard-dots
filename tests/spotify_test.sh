#!/usr/bin/env bash
# Prüft orchard-spotify (PKCE-Anmeldung, Tokens nur in orchard-geheim, Web API, spotifyd als Gerät) und die
# Anbindung im Musikdienst gegen eine Attrappe auf 127.0.0.1. Nie das echte Spotify, nie echte Tokens.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"
PYTHONDONTWRITEBYTECODE=1 python3 "$ROOT/tests/spotify_test.py"
assert_eq "spotify_test.py" "0" "$?"
assert_eq "ohne Befehl: Hinweis" "64" "$("$ROOT/bin/orchard-spotify" >/dev/null 2>&1; echo $?)"
assert_eq "spotifyd in der Paketliste" "1" "$(grep -c '^spotifyd ' "$ROOT/packages/pacman.txt")"
# Funktionen der Wurzel sehen keine ids aus dem Loader (Assistent): sonst scheitert „Mit Spotify verbinden“ still.
assert_eq "Spotify.qml: Wurzel-Funktionen ohne idFeld" "" "$(sed -n '1,/---------- Assistent/p' "$ROOT/orchard/apps/musik/Spotify.qml" | grep -n 'idFeld' || true)"
assert_eq "Spotify.qml: Verbinden fängt Fehler sichtbar ab" "1" "$(grep -c 'Interner Fehler beim Verbinden' "$ROOT/orchard/apps/musik/Spotify.qml")"
assert_eq "kein Herunterladen von Spotify" "" "$(grep -n 'yt-dlp\|ffmpeg' "$ROOT/bin/orchard-spotify" || true)"
finish
