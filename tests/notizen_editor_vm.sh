#!/usr/bin/env bash
# Prüfstand für den Notizen-Editor mit echtem Qt. Nur auf einem Orchard-System (Test-VM) laufen lassen,
# nicht auf dem Mac: braucht quickshell und eine Wayland-Sitzung.
#   bash tests/notizen_editor_vm.sh   → letzte Zeile „ALLES GUT“
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
command -v qs >/dev/null || { echo "qs fehlt – nur in der Test-VM"; exit 0; }
T="$(mktemp -d)"
cp -R "$ROOT/orchard/." "$T/"
cp "$ROOT/tests/notizen_editor_vm.qml" "$T/editorprobe.qml"
python3 - "$T/probe.png" <<'EOF'
import sys, zlib, struct
w, h = 300, 120
roh = b"".join(b"\x00" + bytes([90, 140, 220]) * w for _ in range(h))
def stueck(t, d):
    return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d) & 0xffffffff)
open(sys.argv[1], "wb").write(b"\x89PNG\r\n\x1a\n" + stueck(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 2, 0, 0, 0)) + stueck(b"IDAT", zlib.compress(roh)) + stueck(b"IEND", b""))
EOF
NOTIZ_PROBE="$T/probe.md" BILD_PROBE="probe.png" QS_DISABLE_CRASH_HANDLER=1 timeout 60 qs -p "$T/editorprobe.qml" 2>&1 | grep -aE "OK |FEHLER|ZEIT|BILD|ALLES|TypeError|ReferenceError" | sed 's/.*qml[^:]*: //'
rm -rf "$T"
