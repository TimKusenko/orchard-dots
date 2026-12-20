pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Auslastung des Rechners. Misst nur, solange jemand zuschaut (gebraucht > 0).
Singleton {
    id: wurzel

    property int gebraucht: 0
    property int takt: Flaechen.offen === "uebersicht" ? 2000 : 5000
    property real cpu: 0
    property real ram: 0
    property real ramGb: 0
    property real ramGesamtGb: 0
    property real platte: 0
    property real platteFreiGb: 0
    property real temperatur: 0 // 0 = kein Fühler
    property real runter: 0 // Byte je Sekunde
    property real rauf: 0
    property var verlauf: []
    property var _cpu: null
    property var _netz: null

    function menge(b) {
        const e = ["B", "kB", "MB", "GB", "TB"];
        let i = 0;
        while (b >= 1000 && i < e.length - 1) {
            b /= 1000;
            i++;
        }
        return b.toLocaleString(Sprache.gebiet, "f", b < 10 && i > 1 ? 1 : 0) + " " + e[i];
    }

    Timer {
        interval: wurzel.takt
        running: wurzel.gebraucht > 0 && !Flaechen.gesperrt
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            stat.reload();
            speicher.reload();
            netz.reload();
            if (fuehler.path !== "")
                fuehler.reload();
        }
    }
    Timer {
        interval: 60000
        running: wurzel.gebraucht > 0 && !Flaechen.gesperrt
        repeat: true
        triggeredOnStart: true
        onTriggered: df.running = true
    }
    component Leser: FileView {
        printErrors: false
    }
    Leser {
        id: stat
        path: "/proc/stat"
        onLoaded: {
            const z = text().split("\n")[0].trim().split(/\s+/).slice(1, 9).map(Number);
            const alle = z.reduce((a, b) => a + b, 0), ruhe = z[3] + z[4];
            const v = wurzel._cpu;
            wurzel._cpu = { alle: alle, ruhe: ruhe };
            if (!v || alle <= v.alle)
                return;
            wurzel.cpu = Math.max(0, Math.min(1, 1 - (ruhe - v.ruhe) / (alle - v.alle)));
            wurzel.verlauf = wurzel.verlauf.concat([wurzel.cpu]).slice(-40);
        }
    }
    Leser {
        id: speicher
        path: "/proc/meminfo"
        onLoaded: {
            const hole = n => Number((new RegExp("^" + n + ":\\s+(\\d+)", "m").exec(text()) || [0, 0])[1]) / 1048576;
            const g = hole("MemTotal");
            if (g <= 0)
                return;
            wurzel.ramGesamtGb = g;
            wurzel.ramGb = g - hole("MemAvailable");
            wurzel.ram = wurzel.ramGb / g;
        }
    }
    Leser {
        id: netz
        path: "/proc/net/dev"
        onLoaded: {
            let r = 0, s = 0;
            // Nur echte Karten: Brücken und Tunnel zählten dieselben Daten doppelt.
            for (const z of text().split("\n").slice(2)) {
                const m = /^\s*((?:en|eth|wl|ww)[^:]*):\s*(.*)$/.exec(z);
                if (!m)
                    continue;
                const w = m[2].trim().split(/\s+/).map(Number);
                r += w[0];
                s += w[8];
            }
            const v = wurzel._netz, t = Date.now();
            wurzel._netz = { r: r, s: s, t: t };
            if (!v || t - v.t < 300 || t - v.t > 30000)
                return;
            wurzel.runter = Math.max(0, (r - v.r) * 1000 / (t - v.t));
            wurzel.rauf = Math.max(0, (s - v.s) * 1000 / (t - v.t));
        }
    }
    Leser {
        id: fuehler
        onLoaded: wurzel.temperatur = Number(text()) / 1000 || 0
    }
    Process {
        id: df
        command: ["timeout", "5", "df", "-B1", "--output=avail,size", "/"]
        stdout: StdioCollector {
            onStreamFinished: {
                const w = text.trim().split("\n").pop().trim().split(/\s+/).map(Number);
                if (!(w[1] > 0))
                    return;
                wurzel.platteFreiGb = w[0] / 1e9;
                wurzel.platte = 1 - w[0] / w[1];
            }
        }
    }
    // Den Fühler des Prozessors einmal suchen; die Nummern ändern sich bei jedem Start.
    Process {
        running: wurzel.gebraucht > 0 && fuehler.path === ""
        command: ["sh", "-c", "for h in /sys/class/hwmon/hwmon*; do case \"$(cat \"$h/name\" 2>/dev/null)\" in coretemp|k10temp|zenpower|cpu_thermal) [ -r \"$h/temp1_input\" ] && echo \"$h/temp1_input\" && exit;; esac; done"]
        stdout: StdioCollector {
            onStreamFinished: if (text.trim() !== "")
                fuehler.path = text.trim()
        }
    }
}
