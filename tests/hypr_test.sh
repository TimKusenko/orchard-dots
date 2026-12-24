#!/usr/bin/env bash
# Prüft hypr/hyprland.lua mit einer Attrappe: Tastaturbelegung, Tasten, kaputte Nutzerdateien.
set -uo pipefail
REPO="$(cd "$(dirname "$0")/.." && pwd)"
# shellcheck source=tests/lib.sh
. "$REPO/tests/lib.sh"
if ! command -v lua >/dev/null 2>&1; then
  echo "Hinweis: lua nicht installiert – übersprungen"
  exit 0
fi
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
hat() { case "$1" in *"$2"*) echo ja ;; *) echo nein ;; esac; }
lauf() { # lauf <home>
  HOME="$1" XDG_CONFIG_HOME="" lua "$REPO/tests/hypr_attrappe.lua" "$REPO/hypr/hyprland.lua" "$1" 2>&1
}
neu() {
  H="$TMP/$1"
  mkdir -p "$H/etc/X11/xorg.conf.d" "$H/.config/orchard" "$H/.config/quickshell/orchard" "$H/.config/hypr"
  cp "$REPO/hypr/belegung.lua" "$H/.config/hypr/"
  cp "$REPO/orchard/tasten.json" "$H/.config/quickshell/orchard/"
}
belegung() { printf '%s\n' "$1" | sed -n 's/^config\.input\.kb_layout=//p'; }
variante() { printf '%s\n' "$1" | sed -n 's/^config\.input\.kb_variant=//p'; }

for fall in "KEYMAP=de-latin1|de|" "KEYMAP=de|de|" "KEYMAP=de-latin1-nodeadkeys|de|nodeadkeys" "KEYMAP=us|us|" "KEYMAP=uk|gb|" \
  "KEYMAP=\"fr-latin9\"|fr|" "FONT=x|us|" "KEYMAP=us
XKBLAYOUT=at
XKBVARIANT=nodeadkeys|at|nodeadkeys"; do
  neu "k$RANDOM$RANDOM"
  printf '%s\n' "${fall%%|*}" >"$H/etc/vconsole.conf"
  OUT="$(lauf "$H")"
  rest="${fall#*|}"
  assert_eq "Belegung ${fall%%|*}" "$rest" "$(belegung "$OUT")|$(variante "$OUT")"
done

neu xorg
echo "KEYMAP=us" >"$H/etc/vconsole.conf"
printf 'Section "InputClass"\n  Option "XkbLayout" "de,us"\nEndSection\n' >"$H/etc/X11/xorg.conf.d/00-keyboard.conf"
assert_eq "Belegung aus 00-keyboard.conf hat Vorrang" "de,us" "$(belegung "$(lauf "$H")")"

neu tasten
OUT="$(lauf "$H")"
while IFS= read -r t; do
  assert_eq "Taste gebunden: $t" "ja" "$(hat "$OUT" "bind $t => ")"
done < <(sed -n 's/.*"taste": "\([^"]*\)".*/\1/p' "$REPO/orchard/tasten.json")
assert_eq "Shell startet" "ja" "$(hat "$OUT" "exec orchard-start")"
assert_eq "keine doppelte Taste" "0" "$(printf '%s\n' "$OUT" | sed -n 's/^bind \(.*\) => .*/\1/p' | sort | uniq -d | wc -l | tr -d ' ')"

echo 'return { terminal = "SUPER + T", suche = "KAPUTT", browser = "" }' >"$H/.config/orchard/tasten.lua"
OUT="$(lauf "$H")"
assert_eq "eigene Taste gilt" "ja nein" "$(hat "$OUT" "bind SUPER + T => ") $(hat "$OUT" "bind SUPER + Return => ")"
assert_eq "leere Taste = aus" "nein" "$(hat "$OUT" "bind SUPER + B => ")"
assert_eq "ungültige Taste stört andere nicht" "ja" "$(hat "$OUT" "bind SUPER + A => ")"

echo 'return { das ist kaputt' >"$H/.config/orchard/tasten.lua"
echo 'syntax fehler' >"$H/.config/orchard/eigene.lua"
echo 'return { blur = false, rundung = "falsch", tempo = 0 }' >"$H/.config/orchard/hypr-werte.lua"
OUT="$(lauf "$H")"
assert_eq "kaputte Nutzerdateien: Vorgaben gelten, Shell startet" "ja ja" "$(hat "$OUT" "bind SUPER + Return => ") $(hat "$OUT" "exec orchard-start")"
assert_eq "Werte der Shell: richtiger Typ gilt, falscher nicht" "ja ja" "$(hat "$OUT" "decoration.blur.enabled=false") $(hat "$OUT" "decoration.rounding=12")"

# Fensteranimationen folgen dem Stil aus Einstellungen → Bewegung.
neu stil
echo "KEYMAP=us" >"$H/etc/vconsole.conf"
OUT="$(lauf "$H")"
assert_eq "ohne Stil: Kurve normal" "ja ja" "$(hat "$OUT" "curve orchard 0.2,0.9,0.25,1.04") $(hat "$OUT" "anim windows orchard popin 90% ")"
echo 'return { stil = "dezent", tempo = 2 }' >"$H/.config/orchard/hypr-werte.lua"
OUT="$(lauf "$H")"
assert_eq "dezent: ohne Nachfedern, kaum Wachsen, Tempo gilt" "ja ja ja" "$(hat "$OUT" "curve orchard 0.22,0.9,0.3,1") $(hat "$OUT" "anim windows orchard popin 96% ") $(hat "$OUT" "anim windows orchard popin 96% 1.80")"
echo 'return { stil = "verspielt" }' >"$H/.config/orchard/hypr-werte.lua"
OUT="$(lauf "$H")"
assert_eq "verspielt: federt deutlich" "ja ja" "$(hat "$OUT" "curve orchard 0.3,1.3,0.42,1") $(hat "$OUT" "anim windows orchard popin 82% ")"
echo 'return { stil = "unsinn" }' >"$H/.config/orchard/hypr-werte.lua"
assert_eq "unbekannter Stil: normal" "ja" "$(hat "$(lauf "$H")" "curve orchard 0.2,0.9,0.25,1.04")"
assert_eq "Shell schreibt den Stil" "1" "$(grep -c '\["stil", JSON.stringify(Bewegung.stil)\]' "$REPO/orchard/dienste/Hypr.qml")"

rm "$H/.config/quickshell/orchard/tasten.json"
OUT="$(lauf "$H")"
assert_eq "ohne tasten.json bleibt ein Terminal erreichbar" "ja ja" "$(hat "$OUT" "bind SUPER + Return => ") $(hat "$OUT" "bind CTRL + ALT + T => ")"

finish
