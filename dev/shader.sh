#!/usr/bin/env bash
# Übersetzt die Shader für Qt (braucht qsb aus qt6-shadertools bzw. qtshadertools).
# Die .qsb-Dateien liegen im Repo, damit beim Installieren niemand übersetzen muss.
set -euo pipefail
cd "$(dirname "$0")/../orchard"
qsb="$(command -v qsb || echo /usr/lib/qt6/bin/qsb)"
for f in shader/*.frag module/*/*.frag; do
  "$qsb" --glsl "300 es,330" -o "$f.qsb" "$f"
  echo "$f.qsb: $(wc -c <"$f.qsb" | tr -d ' ') Byte"
done
