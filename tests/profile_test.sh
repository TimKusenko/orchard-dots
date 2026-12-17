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
assert_eq "Symlink-Ziel voll" "orchard/animations-voll.conf" "$(readlink "$H1/.config/hypr/orchard-animations.conf")"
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
assert_eq "Symlink ersetzt" "orchard/animations-sparsam.conf" "$(readlink "$H2/.config/hypr/orchard-animations.conf")"

# 3) unbekannte Stufe und fehlendes Argument ändern nichts
H3="$TMP/h3"
mkdir -p "$H3/.config/orchard" "$H3/.config/hypr"
echo '{"performance":"ausgewogen"}' >"$H3/.config/orchard/config.json"
ln -s orchard/animations-ausgewogen.conf "$H3/.config/hypr/orchard-animations.conf"
out="$(run_profile "$H3" "$BASEPATH" turbo 2>&1)"
rc=$?
assert_eq "turbo: Exit 1" "1" "$rc"
assert_eq "turbo: Meldung" "Stufe muss sparsam, ausgewogen oder voll sein." "$out"
assert_eq "turbo: Config unverändert" "ausgewogen" "$(jq -r .performance "$H3/.config/orchard/config.json")"
assert_eq "turbo: Symlink unverändert" "orchard/animations-ausgewogen.conf" "$(readlink "$H3/.config/hypr/orchard-animations.conf")"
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
assert_eq "kaputte Config: Exit 0 + voll" "voll" "$(jq -r .performance "$H5/.config/orchard/config.json" 2>/dev/null)"

# 6) Repo-Dateien
for s in sparsam ausgewogen voll; do
  assert_file "$HYPR/orchard/animations-$s.conf"
done
for f in general keybinds autostart; do
  assert_file "$HYPR/orchard/$f.conf"
done
assert_file "$HYPR/hyprlock.conf"
assert_file "$HYPR/hypridle.conf"
assert_file "$HYPR/hyprland.conf"
if [ -x "$SCRIPT" ]; then assert_eq "orchard-profile ausführbar" "ja" "ja"; else assert_eq "orchard-profile ausführbar" "ja" "nein"; fi

# Jede source-Zeile zeigt auf eine Repo-Datei; nur das Laufzeit-Profil ist ausgenommen.
# shellcheck disable=SC2088
TPFX="~/.config/hypr/" # wörtliche Tilde, steht so in hyprland.conf
if [ -f "$HYPR/hyprland.conf" ]; then
  while IFS= read -r line; do
    path="${line#*=}"
    path="$(printf '%s' "$path" | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//')"
    case "$path" in
      "${TPFX}orchard-animations.conf") continue ;;
      "$TPFX"*) rel="${path#"$TPFX"}" ;;
      *) rel="__ungültig__:$path" ;;
    esac
    if [ -f "$HYPR/$rel" ]; then
      assert_eq "source $path existiert" "ja" "ja"
    else
      assert_eq "source $path existiert" "ja" "nein"
    fi
  done < <(grep -E '^[[:space:]]*source[[:space:]]*=' "$HYPR/hyprland.conf")
  if grep -qE '^[[:space:]]*source[[:space:]]*=[[:space:]]*~/.config/hypr/orchard-animations\.conf' "$HYPR/hyprland.conf"; then
    assert_eq "hyprland.conf bindet Laufzeit-Profil ein" "ja" "ja"
  else
    assert_eq "hyprland.conf bindet Laufzeit-Profil ein" "ja" "nein"
  fi
fi

finish
