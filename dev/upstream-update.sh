#!/usr/bin/env bash
# Holt eine neue Caelestia-Version in shell/. Arbeitet wie „git subtree pull --squash“, lässt
# aber Caelestias Bilder ohne Lizenzangabe weg, damit sie auch nicht in die Historie kommen.
# Unter denselben Namen liegen in shell/assets/ eigene Bilder; sie bleiben unverändert.
#
#   dev/upstream-update.sh <tag>      z. B. dev/upstream-update.sh v2.7.0
set -euo pipefail

# Sprache: ORCHARD_LANG (de|en), sonst LC_ALL, LC_MESSAGES, LANG. msg "deutsch" "english"
case "${ORCHARD_LANG:-${LC_ALL:-${LC_MESSAGES:-${LANG:-}}}}" in de*) L=de ;; *) L=en ;; esac
msg() { if [ "$L" = de ]; then printf '%s\n' "$1"; else printf '%s\n' "$2"; fi; }

if [ "$#" -ne 1 ] || [ -z "$1" ]; then
  msg "Aufruf: dev/upstream-update.sh <tag>

Holt die Caelestia-Shell in der angegebenen Version (Tag) nach shell/.
Beispiel: dev/upstream-update.sh v2.7.0

Voraussetzungen:
  - sauberer Arbeitsbaum (alles committet)
  - Remote 'caelestia' existiert:
      git remote add caelestia https://github.com/caelestia-dots/shell
  - Das Tag muss zum AUR-Paket caelestia-shell auf dem Zielrechner passen, weil das
    C++-Plugin systemweit installiert ist." "Usage: dev/upstream-update.sh <tag>

Fetches the Caelestia shell in the given version (tag) into shell/.
Example: dev/upstream-update.sh v2.7.0

Requirements:
  - clean working tree (everything committed)
  - the remote 'caelestia' exists:
      git remote add caelestia https://github.com/caelestia-dots/shell
  - The tag must match the AUR package caelestia-shell on the target machine, because
    the C++ plugin is installed system-wide." >&2
  exit 1
fi

TAG="$1"
cd "$(dirname "$0")/.."

if ! git remote get-url caelestia >/dev/null 2>&1; then
  msg "Remote 'caelestia' fehlt. Anlegen mit:" "The remote 'caelestia' is missing. Add it with:" >&2
  echo "  git remote add caelestia https://github.com/caelestia-dots/shell" >&2
  exit 2
fi

OHNE="assets/bongocat.gif assets/dino.png assets/kurukuru.gif assets/wallpaper.webp"

if [ -n "$(git status --porcelain --untracked-files=no)" ]; then
  msg "Der Arbeitsbaum ist nicht sauber. Bitte erst alles committen." \
    "The working tree is not clean. Please commit everything first." >&2
  exit 1
fi

# Letzter übernommener Stand (Squash-Commit) als Vorgänger
ALT="$(git log -1 --grep='^git-subtree-dir: shell$' --format=%H)"
if [ -z "$ALT" ]; then
  msg "Der letzte Caelestia-Stand ist in der Historie nicht zu finden (flacher Klon?)." \
    "Cannot find the last Caelestia version in the history (shallow clone?)." >&2
  exit 1
fi

git fetch --no-tags caelestia "$TAG"
QUELLE="$(git rev-parse 'FETCH_HEAD^{commit}')"

TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export GIT_INDEX_FILE="$TMP/index"
git read-tree "$QUELLE"
# shellcheck disable=SC2086 # Liste ohne Leerzeichen in den Namen
git rm -q --cached --ignore-unmatch -- $OHNE
BAUM="$(git write-tree)"
unset GIT_INDEX_FILE

NEU="$(printf "Squashed 'shell/' changes: Caelestia %s\n\ngit-subtree-dir: shell\ngit-subtree-split: %s\n" "$TAG" "$QUELLE" |
  git commit-tree "$BAUM" -p "$ALT")"
git merge -s recursive -Xsubtree=shell --no-ff -m "Caelestia $TAG als shell/" "$NEU"
