pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Bildschirmhelligkeit über /sys/class/backlight; geschrieben wird mit brightnessctl.
Singleton {
    id: wurzel

    property string geraet: ""
    property int hoechst: 0
    property int roh: 0
    readonly property bool da: geraet !== "" && hoechst > 0
    // Das Auge sieht nicht linear: gleiche Kurve wie brightnessctl -e4.
    readonly property real wert: da ? Math.pow(roh / hoechst, 0.25) : 0
    property real _ziel: -1

    function setze(v) {
        if (!da)
            return;
        _ziel = Math.max(0.05, Math.min(1, v));
        if (!schreiben.running)
            _schreibe();
    }
    function _schreibe() {
        const z = _ziel;
        _ziel = -1;
        schreiben.command = ["brightnessctl", "-q", "-d", geraet, "set", String(Math.max(1, Math.round(hoechst * 0.01), Math.round(Math.pow(z, 4) * hoechst)))];
        schreiben.running = true;
    }

    Process {
        id: schreiben
        onExited: if (wurzel._ziel >= 0)
            wurzel._schreibe()
    }
    Process {
        running: true
        command: ["sh", "-c", "for d in /sys/class/backlight/*; do [ -r \"$d/max_brightness\" ] && echo \"${d##*/} $(cat \"$d/max_brightness\")\" && break; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                const t = text.trim().split(" ");
                if (t.length === 2) {
                    wurzel.hoechst = parseInt(t[1]);
                    wurzel.geraet = t[0];
                }
            }
        }
    }
    FileView {
        path: wurzel.geraet === "" ? "" : "/sys/class/backlight/" + wurzel.geraet + "/brightness"
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: wurzel.roh = parseInt(text()) || 0
    }
}
