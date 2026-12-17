#!/usr/bin/env bash
# Holt eine neue Caelestia-Version in shell/ (git subtree).
#
#   dev/upstream-update.sh <tag>      z. B. dev/upstream-update.sh v2.7.0
set -euo pipefail

if [ "$#" -ne 1 ] || [ -z "$1" ]; then
  cat >&2 <<'HILFE'
Aufruf: dev/upstream-update.sh <tag>

Holt die Caelestia-Shell in der angegebenen Version (Tag) nach shell/.
Beispiel: dev/upstream-update.sh v2.7.0

Voraussetzungen:
  - sauberer Arbeitsbaum (alles committet)
  - Remote 'caelestia' existiert:
      git remote add caelestia https://github.com/caelestia-dots/shell
  - Das Tag muss zum AUR-Paket caelestia-shell auf dem Acer passen, weil das
    C++-Plugin systemweit installiert ist.
HILFE
  exit 1
fi

TAG="$1"
cd "$(dirname "$0")/.."

if ! git remote get-url caelestia >/dev/null 2>&1; then
  echo "Remote 'caelestia' fehlt. Anlegen mit:" >&2
  echo "  git remote add caelestia https://github.com/caelestia-dots/shell" >&2
  exit 2
fi

git subtree pull --prefix=shell caelestia "$TAG" --squash
