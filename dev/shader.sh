#!/usr/bin/env bash
# Übersetzt die Orchard-Shader für Qt (braucht qsb aus qt6-shadertools bzw. qtshadertools).
# Die .qsb-Datei liegt im Repo, damit beim Installieren niemand übersetzen muss.
set -euo pipefail
cd "$(dirname "$0")/../shell/assets/shaders"
qsb="$(command -v qsb || echo /usr/lib/qt6/bin/qsb)"
"$qsb" --glsl "300 es,330" -o orchard-transition.frag.qsb orchard-transition.frag
echo "orchard-transition.frag.qsb: $(wc -c <orchard-transition.frag.qsb | tr -d ' ') Byte"
