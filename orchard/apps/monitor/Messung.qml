import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import "Fuehler.js" as Fuehler
import "Speicher.js" as Speicher

// Was System.qml nicht hat: jeder Kern, Speicher genauer, alle Platten, Programme als Gruppen.
// Gemessen wird im Takt von System und nur, solange das Fenster zu sehen ist.
Scope {
    id: wurzel

    property bool sichtbar: true
    property bool programmeZeigen: false
    property bool leistungZeigen: false // Fühler und Akku nur für die Seite „Leistung“
    property bool speicherZeigen: false // Aufteilung des Arbeitsspeichers nur für die Seite „Speicher“
    property var speicher: null // Speicher.aufteilen(…) oder null
    property int _speicherSchlag: 0
    readonly property int laenge: 60

    property var kerne: [] // je Kern 0…1
    property var _kerne: []
    property var ramVerlauf: []
    property var tempVerlauf: []
    property real cacheGb: 0
    property real swapGb: 0
    property real swapGesamtGb: 0
    property var swapVerlauf: [] // belegt 0…1
    property string swapArt: "" // zram, datei, partition (aus /proc/swaps)
    property var fuehler: [] // [{ name, art, grad, krit }] (Fuehler.js)
    property var akku: null // { name, prozent, status, gesundheit, watt, restMin, zyklen } oder null
    property int _schlag: 0
    property var platten: [] // [{ ort, geraet, art, groesse, frei }]
    property real lesen: 0 // Byte je Sekunde, alle Platten
    property real schreiben: 0
    property var ioVerlauf: []
    property var _io: null
    property var gruppen: [] // [{ schluessel, name, cpu, ram, prozesse: [{ pid, start, name, cpu, ram }], eigen }]
    property var _ticks: null

    // System misst nur, solange das Fenster zu sehen ist und eine Seite Zahlen braucht – sonst ruht alles.
    property bool _zaehlt: false
    function _zaehle() {
        if (sichtbar === _zaehlt)
            return;
        _zaehlt = sichtbar;
        System.gebraucht += sichtbar ? 1 : -1;
    }
    Component.onCompleted: {
        System.takt = Qt.binding(() => Math.max(1, Math.min(10, Number(Einstellungen.wert("monitor.takt", 2)) || 2)) * 1000);
        _zaehle();
    }
    Component.onDestruction: if (_zaehlt)
        System.gebraucht--

    Connections {
        target: System
        function onVerlaufChanged() {
            if (!wurzel.sichtbar)
                return;
            stat.reload();
            speicher.reload();
            io.reload();
            if (wurzel.programmeZeigen)
                laeufer.running = true;
            wurzel.ramVerlauf = wurzel.ramVerlauf.concat([System.ram]).slice(-wurzel.laenge);
            if (wurzel.swapGesamtGb > 0)
                wurzel.swapVerlauf = wurzel.swapVerlauf.concat([wurzel.swapGb / wurzel.swapGesamtGb]).slice(-wurzel.laenge);
            // Fühler und Akku jeden zweiten Takt (ändern sich langsam): ein grep über /sys
            if (wurzel.leistungZeigen && wurzel._schlag++ % 2 === 0)
                sysLauf.running = true;
            // Speicher-Aufteilung jeden dritten Takt: PSS zu lesen kostet den Kernel etwas, und sie ändert sich langsam.
            if (wurzel.speicherZeigen && wurzel._speicherSchlag++ % 3 === 0)
                speicherLauf.running = true;
            if (System.temperatur > 0)
                wurzel.tempVerlauf = wurzel.tempVerlauf.concat([System.temperatur]).slice(-wurzel.laenge);
        }
    }
    onSichtbarChanged: {
        _zaehle();
        if (sichtbar)
            df.running = true;
    }
    onSpeicherZeigenChanged: if (speicherZeigen && sichtbar) {
        _speicherSchlag = 1;
        speicherLauf.running = true;
    }
    onLeistungZeigenChanged: if (leistungZeigen && sichtbar)
        sysLauf.running = true
    Timer {
        interval: 30000
        running: wurzel.sichtbar
        repeat: true
        triggeredOnStart: true
        onTriggered: {
            df.running = true;
            swaps.reload();
        }
    }

    component Leser: FileView {
        printErrors: false
    }
    Leser {
        id: stat
        path: "/proc/stat"
        onLoaded: {
            const neu = [], l = [];
            for (const z of text().split("\n")) {
                if (!/^cpu\d/.test(z))
                    continue;
                const w = z.trim().split(/\s+/).slice(1, 9).map(Number);
                neu.push({ alle: w.reduce((a, b) => a + b, 0), ruhe: w[3] + w[4] });
            }
            const v = wurzel._kerne;
            for (let i = 0; i < neu.length; i++)
                l.push(v[i] && neu[i].alle > v[i].alle ? Math.max(0, Math.min(1, 1 - (neu[i].ruhe - v[i].ruhe) / (neu[i].alle - v[i].alle))) : 0);
            wurzel._kerne = neu;
            if (v.length > 0)
                wurzel.kerne = l;
        }
    }
    Leser {
        id: speicher
        path: "/proc/meminfo"
        onLoaded: {
            const hole = n => Number((new RegExp("^" + n + ":\\s+(\\d+)", "m").exec(text()) || [0, 0])[1]) / 1048576;
            wurzel.cacheGb = hole("Cached") + hole("Buffers");
            wurzel.swapGesamtGb = hole("SwapTotal");
            wurzel.swapGb = wurzel.swapGesamtGb - hole("SwapFree");
        }
    }
    Leser {
        id: swaps
        path: "/proc/swaps"
        onLoaded: {
            const z = text().trim().split("\n").slice(1).map(r => r.trim().split(/\s+/));
            wurzel.swapArt = z.length === 0 ? "" : z.some(w => /zram/.test(w[0])) ? "zram" : z.some(w => w[1] === "file") ? "datei" : "partition";
        }
    }
    // Ein Aufruf liest alle Fühler (hwmon, sonst thermische Zonen) und den Akku; ORCHARD_SYS nur für Tests.
    Process {
        id: sysLauf
        command: ["sh", "-c", "S=${ORCHARD_SYS:-/sys}; grep -sH '' $S/class/hwmon/hwmon*/name $S/class/hwmon/hwmon*/temp*_input $S/class/hwmon/hwmon*/temp*_label $S/class/hwmon/hwmon*/temp*_crit $S/class/thermal/thermal_zone*/type $S/class/thermal/thermal_zone*/temp $S/class/power_supply/*/type $S/class/power_supply/*/present $S/class/power_supply/*/capacity $S/class/power_supply/*/status $S/class/power_supply/*/energy_now $S/class/power_supply/*/energy_full $S/class/power_supply/*/energy_full_design $S/class/power_supply/*/charge_now $S/class/power_supply/*/charge_full $S/class/power_supply/*/charge_full_design $S/class/power_supply/*/voltage_now $S/class/power_supply/*/power_now $S/class/power_supply/*/current_now $S/class/power_supply/*/cycle_count; true"]
        stdout: StdioCollector {
            onStreamFinished: {
                const z = Fuehler.zeilen(text);
                wurzel.fuehler = Fuehler.fuehler(z, Sprache.deutsch);
                wurzel.akku = Fuehler.akku(z);
            }
        }
    }
    Leser {
        id: io
        path: "/proc/diskstats"
        onLoaded: {
            let r = 0, s = 0;
            // Nur ganze Laufwerke, sonst zählten Teile doppelt.
            for (const z of text().split("\n")) {
                const w = z.trim().split(/\s+/);
                if (w.length < 10 || !/^(sd[a-z]+|vd[a-z]+|hd[a-z]+|nvme\d+n\d+|mmcblk\d+)$/.test(w[2]))
                    continue;
                r += Number(w[5]) * 512;
                s += Number(w[9]) * 512;
            }
            const v = wurzel._io, t = Date.now();
            wurzel._io = { r: r, s: s, t: t };
            if (!v || t - v.t < 300)
                return;
            wurzel.lesen = Math.max(0, (r - v.r) * 1000 / (t - v.t));
            wurzel.schreiben = Math.max(0, (s - v.s) * 1000 / (t - v.t));
            wurzel.ioVerlauf = wurzel.ioVerlauf.concat([[wurzel.lesen, wurzel.schreiben]]).slice(-wurzel.laenge);
        }
    }
    Process {
        id: df
        command: ["timeout", "5", "df", "-B1", "-l", "--output=source,fstype,size,avail,target", "-x", "tmpfs", "-x", "devtmpfs", "-x", "efivarfs", "-x", "squashfs", "-x", "overlay", "-x", "ramfs"]
        stdout: StdioCollector {
            onStreamFinished: {
                const l = [], gesehen = {};
                for (const z of text.trim().split("\n").slice(1)) {
                    const w = z.trim().split(/\s+/);
                    if (w.length < 5 || !(Number(w[2]) > 0) || gesehen[w[0]] || w[4].startsWith("/boot") && Number(w[2]) < 2e9)
                        continue;
                    gesehen[w[0]] = true; // Btrfs zeigt dasselbe Gerät mehrfach
                    l.push({ geraet: w[0], art: w[1], groesse: Number(w[2]), frei: Number(w[3]), ort: w.slice(4).join(" ") });
                }
                wurzel.platten = l;
            }
        }
    }

    // Wer belegt den Speicher (Speicher.js): PSS der eigenen Prozesse, Eltern, Befehle. $PPID ist dieses Fenster.
    Process {
        id: speicherLauf
        command: ["sh", "-c", "echo $PPID; echo ===; cat /proc/meminfo; echo ===; grep -s '^Pss:' /proc/[0-9]*/smaps_rollup; echo ===; cat /proc/[0-9]*/stat 2>/dev/null; echo ===; awk 'BEGIN { RS = \"\\0\" } FNR == 1 { printf \"\\n%s \", FILENAME } { printf \"%s \", $0 }' /proc/[0-9]*/cmdline 2>/dev/null; echo"]
        stdout: StdioCollector {
            onStreamFinished: {
                const d = Speicher.aufteilen(text);
                if (d)
                    wurzel.speicher = d;
            }
        }
    }
    // Ein Orchard-Fenster wird gebeten zu schließen (fragt selbst nach, wenn etwas ungesichert ist); andere Programme
    // bekommen TERM wie beim Beenden in „Programme“.
    function schliesse(teil) {
        if (teil.art === "app" && teil.datei !== "")
            Quickshell.execDetached(["qs", "-p", teil.datei, "ipc", "call", "fenster", "menue", "app.beenden"]);
        else
            beende(teil, false);
        Qt.callLater(() => speicherLauf.running = true);
    }

    // Programme: jeder Prozess gehört zu seinem obersten Vorfahren, der noch kein Rahmen ist
    // (Terminal, Shell, Oberfläche). So stehen alle Teile eines Browsers in einer Zeile.
    readonly property var rahmen: Speicher.RAHMEN
    Process {
        id: laeufer
        command: ["sh", "-c", "find /proc -maxdepth 1 -name '[0-9]*' -user \"$(id -u)\" -printf '%f '; echo; head -n1 /proc/stat; cat /proc/[0-9]*/stat 2>/dev/null; echo ===; grep -s '^RssAnon' /proc/[0-9]*/status; echo ===; for p in $(pgrep -u \"$(id -u)\" -x qs); do printf '%s ' \"$p\"; tr '\\0' ' ' <\"/proc/$p/cmdline\"; echo; done 2>/dev/null; echo ===; grep -saom1 '^[^[:cntrl:]]*' /proc/[0-9]*/cmdline"]
        stdout: StdioCollector {
            onStreamFinished: wurzel._werte(text)
        }
    }
    function _werte(text) {
        const [oben, unten, qs, befehle] = text.split("\n===\n");
        // /proc/…/stat kürzt Namen auf 15 Zeichen („xdg-desktop-por“): dann der volle Name aus dem Befehl.
        const voll = {};
        for (const r of (befehle || "").split("\n")) {
            const m = /^\/proc\/(\d+)\/cmdline:(.+)$/.exec(r);
            if (m)
                voll[m[1]] = m[2].split("/").pop().split(" ")[0];
        }
        // Orchard-Programme laufen alle als „qs -p …/musik.qml“: Name aus der Datei, wie ihr Menüeintrag.
        // Die Oberfläche selbst („qs -c orchard“ oder „qs -p …/orchard“) heißt „orchard-oberflaeche“ und lässt sich nicht beenden.
        const programm = {}, oberflaeche = {};
        for (const r of (qs || "").split("\n")) {
            const m = /^(\d+) .*-p \S*\/([a-z]+)\.qml/.exec(r);
            const schale = m ? m[2] === "shell" : /^\d+ .*(-c orchard|-p \S*orchard\/?)( |$)/.test(r);
            const pid = (/^(\d+) /.exec(r) || [])[1];
            if (m && !schale)
                programm[m[1]] = "orchard-" + m[2];
            else if (schale && pid) {
                programm[pid] = "orchard-oberflaeche";
                oberflaeche[pid] = true;
            }
        }
        const z = oben.split("\n");
        if (z.length < 3)
            return;
        const eigene = new Set(z[0].trim().split(" "));
        const alle = z[1].trim().split(/\s+/).slice(1, 9).reduce((a, b) => a + Number(b), 0);
        const ram = {};
        for (const r of (unten || "").split("\n")) {
            const m = /^\/proc\/(\d+)\/status:RssAnon:\s+(\d+)/.exec(r);
            if (m)
                ram[m[1]] = Number(m[2]) * 1024;
        }
        const p = {}, jetzt = {}, v = _ticks;
        for (let i = 2; i < z.length; i++) {
            const a = z[i].indexOf("("), b = z[i].lastIndexOf(")");
            if (a < 1 || b < a)
                continue;
            const pid = z[i].slice(0, a - 1), f = z[i].slice(b + 2).split(" ");
            if (f[1] === "2" || pid === "2")
                continue; // Kernel
            const s = pid + ":" + f[19], t = Number(f[11]) + Number(f[12]);
            jetzt[s] = t;
            p[pid] = { pid: Number(pid), start: f[19], name: programm[pid] ?? langName(z[i].slice(a + 1, b), voll[pid]), app: programm[pid] !== undefined && !oberflaeche[pid], schale: oberflaeche[pid] === true, eltern: f[1], cpu: v ? Math.max(0, t - (v.t[s] ?? t)) / Math.max(1, alle - v.alle) : 0, ram: ram[pid] ?? 0, mein: eigene.has(pid) };
        }
        _ticks = { alle: alle, t: jetzt };
        if (!v)
            return Qt.callLater(() => laeufer.running = true); // gleich die zweite Messung
        const g = {};
        for (const k in p) {
            const x = p[k];
            if (!x.mein)
                continue;
            let w = x;
            for (let n = 0; n < 64; n++) {
                const e = p[w.eltern];
                if (!e || !e.mein || e.pid === 1 || rahmen.indexOf(e.name) >= 0)
                    break;
                w = e;
            }
            const schluessel = w.name;
            g[schluessel] = g[schluessel] ?? { schluessel: schluessel, name: w.name, app: w.app, schale: w.schale, orchard: w.app || w.schale, cpu: 0, ram: 0, prozesse: [] };
            g[schluessel].cpu += x.cpu;
            g[schluessel].ram += x.ram;
            g[schluessel].prozesse.push({ pid: x.pid, start: x.start, name: x.name, cpu: x.cpu, ram: x.ram, eigen: !x.schale && (x.app || System.unantastbar.indexOf(x.name) < 0) });
        }
        const l = Object.values(g);
        for (const x of l) {
            x.prozesse.sort((a, b) => b.cpu - a.cpu || b.ram - a.ram);
            x.eigen = !x.schale && (x.app || System.unantastbar.indexOf(x.name) < 0 && ["sway", "systemd", "login", "greetd", "sudo", "su"].indexOf(x.name) < 0);
        }
        gruppen = l;
    }
    function langName(kurz, befehl) {
        return kurz.length === 15 && befehl && befehl.length > 15 && befehl.startsWith(kurz) ? befehl : kurz;
    }
    function beende(gruppe, hart) {
        for (const p of gruppe.prozesse)
            if (p.eigen)
                Quickshell.execDetached(["sh", "-c", "s=$(sed 's/^.*) //' \"/proc/$1/stat\" | cut -d' ' -f20) && [ \"$s\" = \"$2\" ] && kill -" + (hart ? "KILL" : "TERM") + " \"$1\"", "sh", String(p.pid), String(p.start)]);
    }
}
