#!/usr/bin/env bash
# Prüft orchard-profile und die Hyprland-Dateien im Repo.
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"

SCRIPT="$ROOT/home/.local/bin/orchard-profile"
HYPR="$ROOT/home/.config/hypr"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT

# Fake-hyprctl, das seine Argumente in eine Log-Datei schreibt.
FAKEBIN="$TMP/fakebin"
mkdir -p "$FAKEBIN"
cat >"$FAKEBIN/hyprctl" <<'FAKE'
#!/bin/sh
echo "$*" >>"$HYPRLOG"
FAKE
chmod +x "$FAKEBIN/hyprctl"

# PATH ohne hyprctl: nur die nötigen Werkzeuge per Symlink.
NOHYPR="$TMP/nohypr"
mkdir -p "$NOHYPR"
for t in jq ln mv mktemp mkdir dirname cat rm cp; do
  p="$(command -v "$t")" && ln -s "$p" "$NOHYPR/$t"
done

BASH_BIN="$(command -v bash)"
run_profile() { # run_profile <home> <pfad> <args…>
  local h="$1" p="$2"
  shift 2
  HOME="$h" HYPRLOG="$h/hyprctl.log" PATH="$p" "$BASH_BIN" "$SCRIPT" "$@"
}
BASEPATH="$FAKEBIN:$PATH"

# 1) voll: Symlink, Config, reload
H1="$TMP/h1"
mkdir -p "$H1"
run_profile "$H1" "$BASEPATH" voll >/dev/null 2>&1
assert_eq "Symlink-Ziel voll" "orchard/animations-voll.lua" "$(readlink "$H1/.config/hypr/orchard-animations.lua")"
assert_eq "performance voll" "voll" "$(jq -r .performance "$H1/.config/orchard/config.json")"
assert_eq "hyprctl reload aufgerufen" "reload" "$(cat "$H1/hyprctl.log" 2>/dev/null)"

# 2) vorhandene Config bleibt erhalten, Symlink wird ersetzt
H2="$TMP/h2"
mkdir -p "$H2/.config/orchard"
echo '{"appearance":{"radius":20}}' >"$H2/.config/orchard/config.json"
run_profile "$H2" "$BASEPATH" voll >/dev/null 2>&1
run_profile "$H2" "$BASEPATH" sparsam >/dev/null 2>&1
assert_eq "radius bleibt" "20" "$(jq -r .appearance.radius "$H2/.config/orchard/config.json")"
assert_eq "performance sparsam" "sparsam" "$(jq -r .performance "$H2/.config/orchard/config.json")"
assert_eq "Symlink ersetzt" "orchard/animations-sparsam.lua" "$(readlink "$H2/.config/hypr/orchard-animations.lua")"

# 3) unbekannte Stufe und fehlendes Argument ändern nichts
H3="$TMP/h3"
mkdir -p "$H3/.config/orchard" "$H3/.config/hypr"
echo '{"performance":"ausgewogen"}' >"$H3/.config/orchard/config.json"
ln -s orchard/animations-ausgewogen.lua "$H3/.config/hypr/orchard-animations.lua"
out="$(run_profile "$H3" "$BASEPATH" turbo 2>&1)"
rc=$?
assert_eq "turbo: Exit 1" "1" "$rc"
assert_eq "turbo: Meldung" "Stufe muss sparsam, ausgewogen oder voll sein." "$out"
assert_eq "turbo: Config unverändert" "ausgewogen" "$(jq -r .performance "$H3/.config/orchard/config.json")"
assert_eq "turbo: Symlink unverändert" "orchard/animations-ausgewogen.lua" "$(readlink "$H3/.config/hypr/orchard-animations.lua")"
assert_not_file "$H3/hyprctl.log"
run_profile "$H3" "$BASEPATH" >/dev/null 2>&1
assert_eq "ohne Argument: Exit 1" "1" "$?"

# 4) ohne hyprctl: Exit 0, Config geschrieben
H4="$TMP/h4"
mkdir -p "$H4"
run_profile "$H4" "$NOHYPR" sparsam >/dev/null 2>&1
assert_eq "ohne hyprctl: Exit 0" "0" "$?"
assert_eq "ohne hyprctl: Config" "sparsam" "$(jq -r .performance "$H4/.config/orchard/config.json")"

# 5) kaputte config.json wird ersetzt, nicht zum Absturz
H5="$TMP/h5"
mkdir -p "$H5/.config/orchard"
echo '{kaputt' >"$H5/.config/orchard/config.json"
run_profile "$H5" "$BASEPATH" voll >/dev/null 2>&1
rc=$?
assert_eq "kaputte Config: Exit 0" "0" "$rc"
assert_eq "kaputte Config: voll" "voll" "$(jq -r .performance "$H5/.config/orchard/config.json" 2>/dev/null)"
assert_file "$H5/.config/orchard/config.json.bak"
left=""
for f in "$H5/.config/orchard"/.config.json.*; do [ -e "$f" ] && left="$f"; done
assert_eq "keine tmp-Reste" "" "$left"

# 5b) als root: Abbruch, nichts geschrieben (id per Fake auf dem PATH)
H6="$TMP/h6"
mkdir -p "$H6" "$TMP/fakeroot"
printf '#!/bin/sh\necho 0\n' >"$TMP/fakeroot/id"
chmod +x "$TMP/fakeroot/id"
out="$(run_profile "$H6" "$TMP/fakeroot:$BASEPATH" voll 2>&1)"
rc=$?
assert_eq "root: Exit 1" "1" "$rc"
assert_eq "root: Meldung" "Bitte nicht als root ausführen – die Leistungsstufe gehört deinem Benutzer." "$out"
assert_not_file "$H6/.config/orchard/config.json"

# 6) Repo-Dateien
for s in sparsam ausgewogen voll; do
  assert_file "$HYPR/orchard/animations-$s.lua"
done
for f in general keybinds autostart; do
  assert_file "$HYPR/orchard/$f.lua"
done
assert_file "$HYPR/hyprlock.conf"
assert_file "$HYPR/hypridle.conf"
assert_file "$HYPR/hyprland.lua"
if [ -x "$SCRIPT" ]; then assert_eq "orchard-profile ausführbar" "ja" "ja"; else assert_eq "orchard-profile ausführbar" "ja" "nein"; fi

# Jede require-Zeile in hyprland.lua zeigt auf eine Repo-Datei; nur das Laufzeit-Profil ist ausgenommen.
if [ -f "$HYPR/hyprland.lua" ]; then
  n=0
  while IFS= read -r path; do
    n=$((n + 1))
    case "$path" in
      "./orchard-animations.lua" | "./eigene.lua") continue ;;
      "./"*) rel="${path#./}" ;;
      *) rel="__ungültig__:$path" ;;
    esac
    if [ -f "$HYPR/$rel" ]; then
      assert_eq "require $path existiert" "ja" "ja"
    else
      assert_eq "require $path existiert" "ja" "nein"
    fi
  done < <(grep -oE 'require\(?[[:space:]]*"[^"]+"' "$HYPR/hyprland.lua" | sed -E 's/.*"([^"]+)"/\1/' | grep -v '^$')
  if [ "$n" -ge 4 ]; then assert_eq "mind. 4 require-Zeilen" "ja" "ja"; else assert_eq "mind. 4 require-Zeilen" "ja" "nein"; fi
  if grep -q 'pcall' "$HYPR/hyprland.lua"; then
    assert_eq "hyprland.lua ohne pcall (Fehler bleiben sichtbar)" "ja" "nein"
  else
    assert_eq "hyprland.lua ohne pcall (Fehler bleiben sichtbar)" "ja" "ja"
  fi
  if grep -qF 'io.open' "$HYPR/hyprland.lua" && grep -qF 'eigene.lua' "$HYPR/hyprland.lua"; then
    assert_eq "eigene.lua per Existenzprüfung geladen" "ja" "ja"
  else
    assert_eq "eigene.lua per Existenzprüfung geladen" "ja" "nein"
  fi
  if grep -q 'allow_session_lock_restore *= *true' "$HYPR/orchard/general.lua"; then
    assert_eq "allow_session_lock_restore gesetzt" "ja" "ja"
  else
    assert_eq "allow_session_lock_restore gesetzt" "ja" "nein"
  fi
fi

# Lua-Syntax und doppelte Tastenkombinationen (nur mit lua/luac)
if command -v luac >/dev/null 2>&1; then
  for f in "$HYPR"/*.lua "$HYPR"/orchard/*.lua; do
    if luac -p "$f" 2>/dev/null; then assert_eq "luac -p $(basename "$f")" "ja" "ja"; else assert_eq "luac -p $(basename "$f")" "ja" "nein"; fi
  done
else
  echo "Hinweis: luac nicht installiert – Lua-Syntaxprüfung übersprungen"
fi
if command -v lua >/dev/null 2>&1; then
  out="$(lua "$ROOT/tests/lua/loader_check.lua" "$HYPR/hyprland.lua" "$TMP/loader" 2>&1)"
  assert_eq "hyprland.lua lädt eigene.lua/Profil korrekt" "ok" "$out"
  out="$(lua "$ROOT/tests/lua/binds_check.lua" "$HYPR/orchard/keybinds.lua" 2>&1)"
  assert_eq "keine doppelten Tastenkombinationen" "ok" "${out%% *}"
else
  echo "Hinweis: lua nicht installiert – Doppelbelegungs-Test übersprungen"
fi

finish
