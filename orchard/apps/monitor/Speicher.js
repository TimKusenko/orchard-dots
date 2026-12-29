.pragma library
// Wer belegt den Arbeitsspeicher? Orchard selbst (Oberfläche, Apps, Dienste), andere Programme, System und Kernel.
// Gelesen von Messung.qml (ein kleines sh, nur solange die Seite „Speicher“ zu sehen ist), hier nur Rechnen und
// Benennen, damit es ohne Oberfläche prüfbar ist (tests/monitor_test.js).
//
// Eingabe: Abschnitte, getrennt durch eine Zeile „===“:
//   1. eigene Prozessnummer (das sh fragt $PPID: das ist dieses Fenster)
//   2. /proc/meminfo
//   3. „/proc/<pid>/smaps_rollup:Pss: <kB> kB“ – nur eigene Prozesse sind lesbar, genau die zählen hier
//   4. /proc/<pid>/stat aller Prozesse (Eltern, Name, Startzeit)
//   5. „/proc/<pid>/cmdline <arg0> <arg1> …“ je Zeile
// Speicher je Prozess ist PSS: geteilte Seiten (Qt-Bibliotheken) werden auf alle Teilhaber verteilt, die Summe
// passt also zum belegten Speicher.

// Prozesse, die nur andere tragen (Terminal, Shell, Oberfläche): ihre Kinder sind eigene Programme.
var RAHMEN = ["systemd", "Hyprland", "sway", "qs", "quickshell", "kitty", "foot", "alacritty", "wezterm-gui", "bash", "zsh", "fish", "sh", "dash", "login", "greetd", "sudo", "su", "tmux: server", "dbus-broker", "dbus-daemon", "uwsm", "orchard-start", "orchard-app", "setsid"];
// Läuft im Hintergrund und gehört zum Betrieb: zählt mit, wird aber nie zum Schließen vorgeschlagen.
var HINTERGRUND = /^(systemd|\(sd-pam\)|Hyprland|sway|Xwayland|dbus|pipewire|wireplumber|xdg-|gvfs|at-spi|dconf|gnome-keyring|ssh-agent|gpg-agent|polkit|obex|mpris-proxy|ibus|fcitx|swayidle|hypridle|hyprpaper|grim|wl-|cliphist|greetd|login|sudo|su|setsid|uwsm)/;

var APPS = {
    dateien: ["Dateien", "Files"], assistent: ["Assistent", "Assistant"], infrastruktur: ["Infrastruktur", "Infrastructure"],
    geschaeft: ["Geschäft", "Business"], notizen: ["Notizen", "Notes"], rechner: ["Rechner", "Calculator"], monitor: ["Monitor", "Monitor"],
    fotos: ["Fotos", "Photos"], laden: ["Laden", "Store"], musik: ["Musik", "Music"], vorschau: ["Vorschau", "Preview"],
    aufnahme: ["Aufnahme", "Recorder"], passwoerter: ["Passwörter", "Passwords"], mail: ["Mail", "Mail"], video: ["Video", "Video"],
    kamera: ["Kamera", "Camera"], kalender: ["Kalender", "Calendar"], uhr: ["Uhr", "Clock"], alltag: ["Alltag", "Everyday"],
    einstellungen: ["Einstellungen", "Settings"]
};
var DIENSTE = {
    "agent": ["Agent", "Agent"], "healthbridge": ["Gesundheitsdaten", "Health data"], "kern": ["Kern", "Core"], "kern-server": ["Kern", "Core"],
    "ki-tunnel": ["KI-Verbindung", "AI connection"], "ki-waechter": ["KI-Wächter", "AI watcher"], "mail": ["Mail-Abruf", "Mail fetch"],
    "waechter": ["Wächter", "Watcher"], "weckwort": ["Weckwort", "Wake word"], "musik-mpris": ["Musik-Steuerung", "Music control"],
    "musik-netz": ["Musik im Netz", "Network music"], "vor-dem-schlafen": ["Vor dem Schlafen", "Bedtime"], "spotify": ["Musikdienst", "Music service"], "vpn": ["VPN", "VPN"]
};

function kb(z) {
    return Number(z) * 1024;
}

function meminfo(text) {
    const hole = n => {
        const m = new RegExp("^" + n + ":\\s+(\\d+)", "m").exec(text || "");
        return m ? kb(m[1]) : 0;
    };
    const gesamt = hole("MemTotal"), frei = hole("MemFree");
    // Ältere Kernel ohne MemAvailable: frei + Zwischenspeicher als Näherung.
    const verfuegbar = /^MemAvailable:/m.test(text || "") ? hole("MemAvailable") : frei + hole("Cached") + hole("Buffers");
    return { gesamt: gesamt, frei: frei, verfuegbar: Math.min(gesamt, verfuegbar), swapGesamt: hole("SwapTotal"), swapFrei: hole("SwapFree") };
}

// → { pid: { pid, eltern, name, start, befehl, ram } } nur für Prozesse mit PSS (also eigene).
function prozesse(pssText, statText, cmdText) {
    const p = {};
    for (const z of String(pssText || "").split("\n")) {
        const m = /^\/proc\/(\d+)\/smaps_rollup:Pss:\s+(\d+)/.exec(z);
        if (m)
            p[m[1]] = { pid: Number(m[1]), eltern: "", name: "", start: "", befehl: "", ram: kb(m[2]) };
    }
    for (const z of String(statText || "").split("\n")) {
        const a = z.indexOf("("), b = z.lastIndexOf(")");
        if (a < 1 || b < a)
            continue;
        const x = p[z.slice(0, a - 1)];
        if (!x)
            continue;
        const f = z.slice(b + 2).split(" ");
        x.name = z.slice(a + 1, b);
        x.eltern = f[1];
        x.start = f[19] || "";
    }
    for (const z of String(cmdText || "").split("\n")) {
        const m = /^\/proc\/(\d+)\/cmdline (.*)$/.exec(z);
        if (m && p[m[1]])
            p[m[1]].befehl = m[2].trim();
    }
    return p;
}

function basis(s) {
    return String(s || "").split(" ")[0].split("/").pop();
}

// Ist das ein Orchard-Fenster oder die Oberfläche? → { art: "app"|"oberflaeche", id, datei } oder null
function orchard(x) {
    const b = " " + x.befehl + " ";
    if (["qs", "quickshell"].indexOf(x.name) < 0 && ["qs", "quickshell"].indexOf(basis(x.befehl)) < 0)
        return null;
    let m = /\s-p\s+(\S*\/)?([a-z]+)\.qml\s/.exec(b);
    if (m && m[2] !== "shell")
        return { art: "app", id: m[2], datei: (m[1] || "") + m[2] + ".qml" };
    if (m || /\s-c\s+orchard\s/.test(b) || /\s-p\s+\S*orchard\/?\s/.test(b))
        return { art: "oberflaeche", id: "oberflaeche", datei: "" };
    return null;
}

// orchard-app (die kleine Hülle um jedes Fenster) gehört zu ihrer App, Programme aus bin/orchard-* sind Dienste.
function dienst(x) {
    const m = /(?:^|[\s\/])orchard-([a-z][a-z0-9-]*)(?:\s|$)/.exec(x.befehl + " ") || /^orchard-([a-z][a-z0-9-]*)$/.exec(x.name);
    if (!m)
        return null;
    if (m[1] === "app") {
        const a = /orchard-app\s+([a-z]+)/.exec(x.befehl);
        return a ? { art: "app", id: a[1], datei: "" } : null;
    }
    if (m[1] === "start")
        return null; // trägt nur die Sitzung
    return { art: "dienst", id: m[1], datei: "" };
}

function name(t, de) {
    const w = (d, e) => de ? d : e;
    if (t.art === "oberflaeche")
        return w("Oberfläche", "Desktop shell");
    if (t.art === "app")
        return APPS[t.id] ? APPS[t.id][de ? 0 : 1] : t.id.charAt(0).toUpperCase() + t.id.slice(1);
    if (t.art === "dienst") {
        const n = DIENSTE[t.id];
        return n ? n[de ? 0 : 1] : t.id.split("-").map(s => s.charAt(0).toUpperCase() + s.slice(1)).join(" ");
    }
    return t.id;
}

// Das Ganze: → { gesamt, belegt, verfuegbar, zwischenspeicher, frei, swap, oberflaeche, apps, dienste, andere, system,
//   orchard, mitSystem, leerlauf, selbst, teile: [{ schluessel, art, id, datei, ram, selbst, schliessbar, prozesse }] }
function aufteilen(text) {
    const s = String(text || "").split("\n===\n");
    if (s.length < 5)
        return null;
    const eigen = s[0].trim();
    const mem = meminfo(s[1]);
    if (!(mem.gesamt > 0))
        return null;
    const p = prozesse(s[2], s[3], s[4]);
    const art = {};
    const zuordnen = x => {
        if (art[x.pid] !== undefined)
            return art[x.pid];
        let w = x, ergebnis = null;
        const weg = [];
        for (let n = 0; n < 64 && w; n++) {
            if (art[w.pid] !== undefined) {
                ergebnis = art[w.pid];
                break;
            }
            weg.push(w);
            const o = orchard(w) || dienst(w);
            if (o) {
                ergebnis = o;
                break;
            }
            w = p[w.eltern];
        }
        for (const q of weg)
            art[q.pid] = ergebnis;
        return ergebnis;
    };
    const g = {};
    for (const k in p) {
        const x = p[k];
        let o = zuordnen(x);
        if (!o) {
            // Andere Programme: nach dem obersten Vorfahren, der noch kein Rahmen ist (alle Teile eines Browsers zusammen).
            let w = x;
            for (let n = 0; n < 64; n++) {
                const e = p[w.eltern];
                if (!e || e.pid === 1 || RAHMEN.indexOf(e.name) >= 0 || zuordnen(e))
                    break;
                w = e;
            }
            o = { art: "andere", id: w.name || String(w.pid), datei: "" };
        }
        const schluessel = o.art + ":" + o.id;
        const t = g[schluessel] = g[schluessel] || { schluessel: schluessel, art: o.art, id: o.id, datei: "", ram: 0, selbst: false, schliessbar: false, prozesse: [] };
        if (o.datei)
            t.datei = o.datei;
        t.ram += x.ram;
        t.prozesse.push({ pid: x.pid, start: x.start, name: x.name, ram: x.ram, eigen: true });
        if (String(x.pid) === eigen)
            t.selbst = true;
    }
    const teile = Object.values(g);
    const summe = a => teile.filter(t => t.art === a).reduce((n, t) => n + t.ram, 0);
    for (const t of teile) {
        t.prozesse.sort((a, b) => b.ram - a.ram);
        t.schliessbar = !t.selbst && (t.art === "app" || t.art === "andere" && !HINTERGRUND.test(t.id) && RAHMEN.indexOf(t.id) < 0);
    }
    teile.sort((a, b) => b.ram - a.ram);
    const belegt = mem.gesamt - mem.verfuegbar;
    const oberflaeche = summe("oberflaeche"), apps = summe("app"), dienste = summe("dienst"), andere = summe("andere");
    // Was die eigenen Prozesse nicht erklären: Kernel, Systemdienste, Treiber, Grafikspeicher.
    const system = Math.max(0, belegt - oberflaeche - apps - dienste - andere);
    const selbst = teile.filter(t => t.selbst).reduce((n, t) => n + t.ram, 0);
    return {
        gesamt: mem.gesamt,
        belegt: belegt,
        verfuegbar: mem.verfuegbar,
        zwischenspeicher: Math.max(0, mem.verfuegbar - mem.frei), // gibt das System bei Bedarf selbst frei
        frei: mem.frei,
        swap: Math.max(0, mem.swapGesamt - mem.swapFrei),
        swapGesamt: mem.swapGesamt,
        oberflaeche: oberflaeche,
        apps: apps,
        dienste: dienste,
        andere: andere,
        system: system,
        orchard: oberflaeche + apps + dienste,
        // Orchard mit System: alles außer fremden Programmen (Ziel ≤ 1,8 GB).
        mitSystem: Math.max(0, belegt - andere),
        // Leerlauf: so viel bliebe, wenn alle Fenster zu sind – Oberfläche, Dienste, System (Ziel ≤ 1,2 GB).
        leerlauf: system + oberflaeche + dienste,
        selbst: selbst,
        teile: teile
    };
}

// Was sich am meisten lohnt: schließbare Teile ab 10 MB, größte zuerst. → { liste, summe }
function vorschlaege(d, hoechstens) {
    if (!d)
        return { liste: [], summe: 0 };
    const l = d.teile.filter(t => t.schliessbar && t.ram >= 10e6).slice(0, hoechstens || 6);
    return { liste: l, summe: l.reduce((n, t) => n + t.ram, 0) };
}

// Stand zum Ziel: 0 im Ziel, 1 knapp (über 90 %), 2 darüber.
function ziel(wert, grenze) {
    if (!(grenze > 0))
        return 0;
    return wert > grenze ? 2 : wert > grenze * 0.9 ? 1 : 0;
}
