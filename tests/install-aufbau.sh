# Gemeinsamer Aufbau für install_*_test.sh: Fake-Home (ORCHARD_TEST_ROOT), kleines
# Fake-Repo und Stub-Befehle (pacman, yay, sudo, caelestia, git, curl, id).
# shellcheck shell=bash disable=SC2034 # OUT und RC benutzen die Tests
# ROOT setzt der aufrufende Test.
# shellcheck source=tests/lib.sh
. "$ROOT/tests/lib.sh"

TMP="$(mktemp -d)"
trap 'chmod -R u+rwx "$TMP" 2>/dev/null; rm -rf "$TMP"' EXIT

# --- Fake-Repo (Checkout) ----------------------------------------------------
REPO="$TMP/repo"
mkdir -p "$REPO/dev" "$REPO/packages" "$REPO/shell/modules" "$REPO/overlay/caelestia" "$REPO/home/.local/bin"
cp "$ROOT/install.sh" "$ROOT/uninstall.sh" "$ROOT/zuruecksetzen.sh" "$REPO/" 2>/dev/null
cp "$ROOT/dev/sync.sh" "$REPO/dev/"
cp "$ROOT/home/.local/bin/orchard-wallpapers" "$ROOT/home/.local/bin/orchard-apps" "$ROOT/home/.local/bin/orchard-style" "$ROOT/home/.local/bin/orchard-shell" "$REPO/home/.local/bin/"
cp -R "$ROOT/styles" "$REPO/"
cp "$ROOT/packages/apps.txt" "$REPO/packages/"
printf '# Kommentar\nopenssh\n\nrsync   # mit Kommentar\njq\n' >"$REPO/packages/pacman.txt"
echo "// shell" >"$REPO/shell/shell.qml"
echo "// modul" >"$REPO/shell/modules/a.qml"
echo '{"orchard":true}' >"$REPO/overlay/caelestia/shell.json"
echo "return {}" >"$REPO/overlay/caelestia/hypr-vars.lua"
echo "-- user" >"$REPO/overlay/caelestia/hypr-user.lua"
echo '{"desktop":true}' >"$REPO/overlay/caelestia/orchard.json"

ARCH="$TMP/arch-release"
touch "$ARCH"

# --- Stubs -------------------------------------------------------------------
STUBS="$TMP/stubs"
mkdir -p "$STUBS"
cat >"$STUBS/pacman" <<'EOF'
#!/bin/sh
echo "pacman $*" >>"$STUB_LOG"
case "$1" in
  -Q)
    shift
    for p in "$@"; do grep -qx "$p" "$STUB_INSTALLED" 2>/dev/null || exit 1; done
    exit 0
    ;;
  -S)
    shift
    for p in "$@"; do
      case "$p" in -*) ;; *) grep -qx "$p" "$STUB_INSTALLED" 2>/dev/null || echo "$p" >>"$STUB_INSTALLED" ;; esac
    done
    ;;
esac
exit 0
EOF
# yay: STUB_YAY_FEHLT="<Paket>:<n>" lässt die ersten n Versuche mit diesem Paket scheitern.
{
  cat <<'EOF'
#!/bin/sh
echo "yay $*" >>"$STUB_LOG"
p="${STUB_YAY_FEHLT%%:*}"
case " $* " in
  *" ${p:-nie} "*) [ "$(grep -c "^yay .*$p" "$STUB_LOG")" -gt "${STUB_YAY_FEHLT#*:}" ] || exit "${STUB_YAY_RC:-1}" ;;
esac
EOF
  sed '1,2d' "$STUBS/pacman"
} >"$STUBS/yay"
cat >"$STUBS/sudo" <<'EOF'
#!/bin/sh
echo "sudo $*" >>"$STUB_LOG"
case "$*" in *" ${STUB_SUDO_FAIL:-nie}") exit 1 ;; esac
exec "$@"
EOF
cat >"$STUBS/caelestia" <<'EOF'
#!/bin/sh
echo "caelestia $*" >>"$STUB_LOG"
if [ "$1" = install ]; then
  mkdir -p "$ORCHARD_TEST_ROOT/.config/hypr"
  echo 'package.path = home .. "/.config/caelestia/?.lua"' >"$ORCHARD_TEST_ROOT/.config/hypr/hyprland.lua"
  [ -z "${STUB_CAELESTIA_FAIL:-}" ] || exit 1 # mitten im Einrichten abgebrochen
  for p in "$ORCHARD_TEST_ROOT"/.mozilla/firefox/*.default*; do # wie manifest.toml der Dots
    [ -d "$p" ] || continue
    mkdir -p "$p/chrome"
    rm -f "$p/user.js"
    echo "// caelestia" >"$p/user.js"
    echo "/* caelestia */" >"$p/chrome/userChrome.css"
  done
fi
exit 0
EOF
cat >"$STUBS/git" <<'EOF'
#!/bin/sh
echo "git $*" >>"$STUB_LOG"
if [ "$1" = clone ]; then
  [ -n "${STUB_GIT_FAIL:-}" ] && exit 128
  for last in "$@"; do :; done
  cp -R "$STUB_GIT_SRC" "$last" && mkdir -p "$last/.git"
fi
exit 0
EOF
cat >"$STUBS/curl" <<'EOF'
#!/bin/sh
echo "curl $*" >>"$STUB_LOG"
exit 22
EOF
cat >"$STUBS/id" <<'EOF'
#!/bin/sh
if [ "$1" = -u ]; then echo "${STUB_UID:-1000}"; else /usr/bin/id "$@"; fi
EOF
# tar: protokolliert und ruft das echte tar. STUB_TAR_FAIL → Fehler ohne Archiv,
# STUB_TAR_LEER → 0-Byte-Archiv mit Exit 0.
REAL_TAR="$(command -v tar)"
cat >"$STUBS/tar" <<STUBENDE
#!/bin/sh
echo "tar \$*" >>"\$STUB_LOG"
case "\$1" in
  -c*)
    [ -n "\${STUB_TAR_FAIL:-}" ] && { echo "tar: kaputt" >&2; exit 2; }
    [ -n "\${STUB_TAR_LEER:-}" ] && { : >"\$2"; exit 0; }
    ;;
esac
exec "$REAL_TAR" "\$@"
STUBENDE
chmod +x "$STUBS"/*

# Stub-Verzeichnis ohne yay und mit nur den nötigen Systemwerkzeugen (auch auf Arch).
# gzip: GNU tar ruft es für -z als eigenes Programm auf (bsdtar packt selbst).
NOYAY="$TMP/stubs-ohne-yay"
mkdir -p "$NOYAY"
for s in pacman sudo caelestia git curl id; do ln -s "$STUBS/$s" "$NOYAY/$s"; done
for tool in bash sh cat grep sed mkdir cp rm date find sort dirname basename mv tr cut ls cksum cmp rsync touch head wc \
  tar gzip du readlink tail awk chmod rmdir sleep diff mktemp env; do
  p="$(command -v "$tool")" && ln -s "$p" "$NOYAY/$tool"
done

# run <home> <args…>; setzt OUT und RC. Weitere Umgebung per Variablen davor.
run_install() {
  local h="$1"
  shift
  OUT="$(PATH="${RUN_PATH:-$STUBS:$PATH}" ORCHARD_TEST_ROOT="$h" ORCHARD_ARCH_RELEASE="${RUN_ARCH:-$ARCH}" \
    ORCHARD_TTY="${RUN_TTY:-$TMP/kein-tty}" STUB_LOG="$h.log" STUB_INSTALLED="$h.pakete" \
    STUB_UID="${RUN_UID:-1000}" STUB_GIT_SRC="$REPO" ORCHARD_PAUSE=0 bash "${RUN_SCRIPT:-$REPO/install.sh}" "$@" 2>&1 </dev/null)"
  RC=$?
}
run_uninstall() {
  local h="$1"
  shift
  OUT="$(PATH="$STUBS:$PATH" ORCHARD_TEST_ROOT="$h" STUB_LOG="$h.log" bash "$REPO/uninstall.sh" "$@" 2>&1 </dev/null)"
  RC=$?
}
has() { case "$1" in *"$2"*) echo ja ;; *) echo nein ;; esac; }
snapshot() { (cd "$1" && find . -print | sort && find . -type f -exec cksum {} + | sort); }
log_count() { if [ -f "$1.log" ]; then grep -c -- "$2" "$1.log" || true; else echo 0; fi; }

# Grundzustand: Caelestia schon eingerichtet, eigene shell.json und hypr-vars.lua.
make_home() {
  local h="$1"
  mkdir -p "$h/.config/hypr" "$h/.config/caelestia/monitors"
  echo 'require("hypr-vars") -- /.config/caelestia/' >"$h/.config/hypr/hyprland.lua"
  echo '{"meins":1}' >"$h/.config/caelestia/shell.json"
  echo "-- meine vars" >"$h/.config/caelestia/hypr-vars.lua"
  echo '{"state":1}' >"$h/.config/caelestia/monitors/x.json"
  printf 'caelestia-cli\ncaelestia-shell\nopenssh\n' >"$h.pakete"
}
