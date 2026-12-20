pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Auslastung des Rechners. Misst nur, solange jemand zuschaut (gebraucht > 0).
Singleton {
    id: wurzel

    property int gebraucht: 0
    property int takt: Flaechen.offen === "uebersicht" ? Math.max(1, Math.min(30, Einstellungen.wert("uebersicht.takt", 2))) * 1000 : 5000
    property real cpu: 0
    property real ram: 0
    property real ramGb: 0
    property real ramGesamtGb: 0
    property real platte: 0
    property real platteFreiGb: 0
    property real temperatur: 0 // 0 = kein Fühler
    property real runter: 0 // Byte je Sekunde
    property real rauf: 0
    property var verlauf: [] // Prozessor, 0…1
    property var netzVerlauf: [] // [herunter, hinauf]
    property real laufzeit: 0 // Sekunden seit dem Start
    property real grafikMhz: 0 // 0 = nicht lesbar
    property real grafikMaxMhz: 0
    property real grafik: -1 // Auslastung 0…1, -1 = nicht lesbar

    // Die hungrigsten Programme; gemessen nur, solange programmeGebraucht > 0.
    property int programmeGebraucht: 0
    property var programme: [] // [{ pid, start, name, cpu (0…1 des ganzen Rechners), ram (Byte), eigen }]
    property var _ticks: null
    readonly property var unantastbar: ["Hyprland", "quickshell", "qs", "systemd", "(sd-pam)", "dbus-broker", "dbus-broker-lau", "dbus-daemon", "pipewire", "pipewire-pulse", "wireplumber", "Xwayland"]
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

    function dauer(s) {
        const t = Math.floor(s / 86400), h = Math.floor(s / 3600) % 24, m = Math.floor(s / 60) % 60;
        if (t > 0)
            return t + Sprache.t(t === 1 ? " Tag " : " Tage ", t === 1 ? " day " : " days ") + h + Sprache.t(" Std.", " h");
        return (h > 0 ? h + Sprache.t(" Std. ", " h ") : "") + m + Sprache.t(" Min.", " min");
    }
    // Nur, wenn es noch derselbe Prozess ist: Nummern werden wiederverwendet.
    function beende(p) {
        if (p.eigen)
            Quickshell.execDetached(["sh", "-c", "s=$(sed 's/^.*) //' \"/proc/$1/stat\" | cut -d' ' -f20) && [ \"$s\" = \"$2\" ] && kill -TERM \"$1\"", "sh", String(p.pid), String(p.start)]);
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
            zeit.reload();
            if (fuehler.path !== "")
                fuehler.reload();
            if (grafikLeser.path !== "")
                grafikLeser.reload();
        }
    }
    Timer {
        interval: 600000
        running: wurzel.gebraucht > 0 && !Flaechen.gesperrt
        repeat: true
        triggeredOnStart: true
        onTriggered: df.running = true
    }
    onProgrammeGebrauchtChanged: if (programmeGebraucht === 0) {
        _ticks = null;
        programme = [];
    }
    Timer {
        // Zwei Messungen braucht es, bis Zahlen da sind: die zweite kommt schnell.
        interval: wurzel.programme.length === 0 ? 800 : Math.max(2000, wurzel.takt)
        running: wurzel.programmeGebraucht > 0 && !Flaechen.gesperrt
        repeat: true
        triggeredOnStart: true
        onTriggered: laeufer.running = true
    }
    Process {
        id: laeufer
        command: ["sh", "-c", "find /proc -maxdepth 1 -name '[0-9]*' -user \"$(id -u)\" -printf '%f '; echo; head -n1 /proc/stat; cat /proc/[0-9]*/stat 2>/dev/null"]
        stdout: StdioCollector {
            onStreamFinished: {
                const z = text.split("\n");
                if (wurzel.programmeGebraucht === 0 || z.length < 3)
                    return;
                const eigene = new Set(z[0].trim().split(" "));
                const alle = z[1].trim().split(/\s+/).slice(1, 9).reduce((a, b) => a + Number(b), 0);
                const jetzt = {}, l = [], v = wurzel._ticks;
                for (let i = 2; i < z.length; i++) {
                    const a = z[i].indexOf("("), b = z[i].lastIndexOf(")");
                    if (a < 1 || b < a)
                        continue;
                    const pid = z[i].slice(0, a - 1), name = z[i].slice(a + 1, b), f = z[i].slice(b + 2).split(" ");
                    const s = pid + ":" + f[19], t = Number(f[11]) + Number(f[12]);
                    jetzt[s] = t;
                    if (v && f[1] !== "2" && pid !== "2")
                        l.push({ pid: Number(pid), start: f[19], name: name, cpu: Math.max(0, t - (v.t[s] ?? t)) / Math.max(1, alle - v.alle), ram: Number(f[21]) * 4096, eigen: eigene.has(pid) && wurzel.unantastbar.indexOf(name) < 0 });
                }
                wurzel._ticks = { alle: alle, t: jetzt };
                if (v)
                    wurzel.programme = l.sort((a, b) => b.cpu - a.cpu || b.ram - a.ram).slice(0, 5);
            }
        }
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
            wurzel.netzVerlauf = wurzel.netzVerlauf.concat([[wurzel.runter, wurzel.rauf]]).slice(-40);
        }
    }
    Leser {
        id: fuehler
        onLoaded: wurzel.temperatur = Number(text()) / 1000 || 0
    }
    Leser {
        id: zeit
        path: "/proc/uptime"
        onLoaded: wurzel.laufzeit = Number(text().split(" ")[0]) || 0
    }
    Leser {
        id: grafikLeser
        property bool prozent: false
        onLoaded: {
            const n = Number(text()) || 0;
            if (prozent)
                wurzel.grafik = n / 100;
            else
                wurzel.grafikMhz = n;
        }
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
    // Grafik: bei AMD die Auslastung, bei Intel der Takt. Was es nicht gibt, bleibt aus.
    property bool _grafikGesucht: false
    Process {
        running: wurzel.gebraucht > 0 && !wurzel._grafikGesucht
        command: ["sh", "-c", "for c in /sys/class/drm/card*; do [ -r \"$c/device/gpu_busy_percent\" ] && echo \"$c/device/gpu_busy_percent\" && exit; for p in gt/gt0/rps_cur_freq_mhz:gt/gt0/rps_max_freq_mhz gt_cur_freq_mhz:gt_max_freq_mhz; do [ -r \"$c/${p%:*}\" ] && echo \"$c/${p%:*} $(cat \"$c/${p#*:}\" 2>/dev/null)\" && exit; done; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                wurzel._grafikGesucht = true;
                const w = text.trim().split(" ");
                if (w[0] === "")
                    return;
                grafikLeser.prozent = w[0].endsWith("percent");
                wurzel.grafikMaxMhz = Number(w[1]) || 0;
                grafikLeser.path = w[0];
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
