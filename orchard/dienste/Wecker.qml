pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Timer, Wecker und Kalender-Erinnerungen. Läuft weiter, auch wenn Karte oder Uhr zu sind.
// Alles steht in einer Datei (wecker.json), die Shell und Uhr-App teilen: Die App ändert sie, die Shell klingelt.
// Sparsam: der Sekundentakt läuft nur, solange ein Timer läuft oder etwas klingelt; sonst prüft ein
// Minutentakt nur, wenn ein Wecker an ist oder Erinnerungen anstehen.
Singleton {
    id: wurzel

    // Nur die Shell klingelt und meldet; Programme (orchard-app setzt ORCHARD_APP) zeigen und ändern nur.
    readonly property bool zustaendig: (Quickshell.env("ORCHARD_APP") || "") === ""
    readonly property string pfad: Einstellungen.zustandOrdner + "/wecker.json"
    property var zustand: ({ timer: [], wecker: [], klingelt: [], schlummer: [], zuletzt: [] })
    readonly property var timer: zustand.timer ?? []
    readonly property var wecker: zustand.wecker ?? []
    readonly property var klingelt: zustand.klingelt ?? []
    readonly property var schlummer: zustand.schlummer ?? []
    readonly property var zuletzt: zustand.zuletzt ?? []
    property real jetzt: Date.now()

    // ── Wie bisher (Karte, Leiste, Assistent): der Timer, der als nächster abläuft ──
    readonly property var vorn: {
        let b = null;
        for (const t of timer)
            if (t.ende > 0 && (b === null || t.ende < b.ende))
                b = t;
        return b;
    }
    readonly property real ende: vorn?.ende ?? 0
    readonly property bool laeuft: vorn !== null
    readonly property real rest: vorn ? Math.max(0, Math.ceil((vorn.ende - jetzt) / 1000)) : 0
    function starte(minuten) {
        timerNeu(Math.round(minuten * 60), "");
    }
    function dazu(minuten) {
        if (vorn)
            _aendere(z => {
                const t = z.timer.find(x => x.id === vorn.id);
                if (t && t.ende > 0) {
                    t.ende += minuten * 60000;
                    t.dauer += minuten * 60;
                }
            });
    }
    function stoppe() {
        if (vorn)
            timerWeg(vorn.id);
    }

    // ── Timer ──
    function restVon(t) {
        return t.ende > 0 ? Math.max(0, Math.ceil((t.ende - jetzt) / 1000)) : (t.rest ?? t.dauer);
    }
    function timerNeu(sekunden, name) {
        if (sekunden < 1)
            return;
        _aendere(z => {
            z.timer.push({ id: "t" + Date.now().toString(36) + Math.floor(Math.random() * 1000), name: name || "", dauer: sekunden, ende: Date.now() + sekunden * 1000, rest: sekunden });
            z.zuletzt = [sekunden].concat((z.zuletzt || []).filter(s => s !== sekunden)).slice(0, 6);
        });
    }
    function timerPause(id) {
        _aendere(z => {
            const t = z.timer.find(x => x.id === id);
            if (t && t.ende > 0) {
                t.rest = Math.max(1, Math.ceil((t.ende - Date.now()) / 1000));
                t.ende = 0;
            }
        });
    }
    function timerWeiter(id) {
        _aendere(z => {
            const t = z.timer.find(x => x.id === id);
            if (t && t.ende === 0)
                t.ende = Date.now() + (t.rest ?? t.dauer) * 1000;
        });
    }
    function timerWeg(id) {
        _aendere(z => z.timer = z.timer.filter(x => x.id !== id));
    }

    // ── Wecker: { id, zeit: "07:00", tage: [1..5] (0 = Sonntag), an, name, schlummern } ──
    function weckerSetze(w) {
        _aendere(z => {
            const i = z.wecker.findIndex(x => x.id === w.id);
            const neu = Object.assign({ id: "w" + Date.now().toString(36), zeit: "07:00", tage: [], an: true, name: "", schlummern: true }, w);
            if (i >= 0)
                z.wecker[i] = neu;
            else
                z.wecker.push(neu);
            z.wecker.sort((a, b) => a.zeit.localeCompare(b.zeit));
            z.schlummer = z.schlummer.filter(s => s.id !== neu.id);
        });
    }
    function weckerWeg(id) {
        _aendere(z => {
            z.wecker = z.wecker.filter(x => x.id !== id);
            z.schlummer = z.schlummer.filter(s => s.id !== id);
        });
    }
    // Nächster Zeitpunkt eines Weckers in ms (0 = aus).
    function naechstesMal(w, ab) {
        if (!w.an)
            return 0;
        const teile = w.zeit.split(":");
        const d = new Date(ab);
        d.setHours(Number(teile[0]), Number(teile[1]), 0, 0);
        for (let i = 0; i < 8; i++) {
            if (d.getTime() > ab && ((w.tage ?? []).length === 0 || w.tage.indexOf(d.getDay()) >= 0))
                return d.getTime();
            d.setDate(d.getDate() + 1);
        }
        return 0;
    }
    readonly property real naechsterWecker: {
        let b = 0;
        for (const w of wecker) {
            const t = naechstesMal(w, jetzt - 1);
            if (t > 0 && (b === 0 || t < b))
                b = t;
        }
        for (const s of schlummer)
            if (b === 0 || s.bis < b)
                b = s.bis;
        return b;
    }

    // ── Klingeln ──
    function schlummern(id) {
        const k = klingelt.find(x => x.id === id);
        const minuten = Math.max(1, Einstellungen.wert("uhr.schlummerMinuten", 9));
        _aendere(z => {
            z.klingelt = z.klingelt.filter(x => x.id !== id);
            if (k && k.art === "wecker")
                z.schlummer = z.schlummer.filter(s => s.id !== id).concat([{ id: id, bis: Date.now() + minuten * 60000, name: k.name }]);
        });
    }
    function ausschalten(id) {
        _aendere(z => {
            const k = z.klingelt.find(x => x.id === id);
            z.klingelt = z.klingelt.filter(x => x.id !== id);
            z.schlummer = z.schlummer.filter(s => s.id !== id);
            // Ein einmaliger Wecker geht nach dem Klingeln aus, wie man es erwartet.
            const w = z.wecker.find(x => x.id === id);
            if (k && w && (w.tage ?? []).length === 0)
                w.an = false;
        });
    }
    function alleAus() {
        for (const k of klingelt)
            ausschalten(k.id);
    }

    // ── Datei ──
    function _lies(text) {
        try {
            const o = JSON.parse(text || "{}");
            for (const k of ["timer", "wecker", "klingelt", "schlummer", "zuletzt"])
                if (!Array.isArray(o[k]))
                    o[k] = [];
            zustand = o;
        } catch (e) {}
    }
    // Frisch lesen, ändern, schreiben: Shell und Uhr-App schreiben dieselbe Datei.
    function _aendere(f) {
        datei.reload();
        let z;
        try {
            z = JSON.parse(datei.text() || "{}");
        } catch (e) {
            z = JSON.parse(JSON.stringify(zustand));
        }
        for (const k of ["timer", "wecker", "klingelt", "schlummer", "zuletzt"])
            if (!Array.isArray(z[k]))
                z[k] = [];
        f(z);
        zustand = z;
        jetzt = Date.now();
        datei.setText(JSON.stringify(z, null, 1) + "\n");
    }
    FileView {
        id: datei
        path: wurzel.pfad
        blockLoading: true
        atomicWrites: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: wurzel._lies(text())
        Component.onCompleted: wurzel._lies(text() || "")
    }

    // ── Takt ──
    readonly property bool sekunden: laeuft || klingelt.length > 0
    Timer {
        interval: 1000
        repeat: true
        running: wurzel.sekunden
        onTriggered: {
            wurzel.jetzt = Date.now();
            if (wurzel.zustaendig)
                wurzel._pruefeTimer();
        }
    }
    function _pruefeTimer() {
        const fertig = timer.filter(t => t.ende > 0 && t.ende <= Date.now());
        if (fertig.length === 0)
            return;
        _aendere(z => {
            for (const t of fertig) {
                z.timer = z.timer.filter(x => x.id !== t.id);
                z.klingelt.push({ id: t.id, art: "timer", name: t.name || "", seit: Date.now(), dauer: t.dauer });
            }
        });
        _klingle(Sprache.t("Timer abgelaufen", "Timer finished"), fertig.map(t => t.name).filter(n => n !== "").join(", "));
    }

    // Kalender-Erinnerungen: orchard-kalender legt die der nächsten Tage hier ab.
    property var plan: ({ liste: [], konten: 0, erstellt: 0 })
    FileView {
        id: planDatei
        path: wurzel.zustaendig ? Einstellungen.zustandOrdner + "/erinnerungen.json" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                wurzel.plan = JSON.parse(text() || "{}");
            } catch (e) {}
        }
    }
    readonly property bool erinnern: Einstellungen.wert("kalender.mitteilungen", true) === true
    // Was in der Minute fällig war, seit zuletzt nachgesehen wurde (auch nach dem Aufwachen aus dem Ruhezustand).
    property real _geprueft: Date.now()
    Timer {
        interval: 30000
        repeat: true
        running: wurzel.zustaendig // halbminütlich: Wecker, Erinnerungen, Abgleich – kostet kaum etwas
        triggeredOnStart: true
        onTriggered: wurzel._pruefeZeit()
    }
    function _pruefeZeit() {
        const t = Date.now(), von = Math.max(_geprueft, t - 60 * 60000); // höchstens eine Stunde nachholen
        jetzt = t;
        // Wecker und Schlummern
        const faellig = [];
        for (const w of wecker) {
            const m = naechstesMal(w, von - 1);
            if (m > 0 && m <= t)
                faellig.push({ id: w.id, art: "wecker", name: w.name || "", seit: t, zeit: w.zeit });
        }
        for (const s of schlummer)
            if (s.bis <= t)
                faellig.push({ id: s.id, art: "wecker", name: s.name || "", seit: t });
        if (faellig.length > 0) {
            _aendere(z => {
                z.schlummer = z.schlummer.filter(s => s.bis > t);
                for (const f of faellig)
                    if (!z.klingelt.some(k => k.id === f.id))
                        z.klingelt.push(f);
            });
            _klingle(Sprache.t("Wecker", "Alarm"), faellig.map(f => f.name).filter(n => n !== "").join(", "));
        }
        // Erinnerungen an Termine und Aufgaben
        if (erinnern)
            for (const e of plan.liste ?? [])
                if (e.zeit > von && e.zeit <= t)
                    _melde(e);
        _geprueft = t;
        // Plan auffrischen (er reicht acht Tage), Abgleich mit den Servern
        if (t - (plan.erstellt ?? 0) > 12 * 3600000)
            Quickshell.execDetached(["orchard-kalender", "plane"]);
        const abgleich = Einstellungen.wert("kalender.abgleichMinuten", 15);
        if ((plan.konten ?? 0) > 0 && abgleich > 0 && t - _abgeglichen >= abgleich * 60000) {
            _abgeglichen = t;
            Quickshell.execDetached(["orchard-kalender", "abgleich"]);
        }
    }
    property real _abgeglichen: Date.now()
    function _melde(e) {
        Klang.spiele("mitteilung");
        // Mit „Öffnen“: zeigt den Tag im Kalender. Werte gehen als Argumente an sh, nie in den Befehl selbst.
        const skript = 'a=$(notify-send -w -a "$1" -i "$2" -A oeffnen="$3" -- "$4" "$5"); [ "$a" = oeffnen ] && exec orchard-app kalender "$6"';
        Quickshell.execDetached(["sh", "-c", skript, "sh", Sprache.t(e.art === "aufgabe" ? "Erinnerungen" : "Kalender", e.art === "aufgabe" ? "Reminders" : "Calendar"),
            e.art === "aufgabe" ? "task-due" : "x-office-calendar", Sprache.t("Öffnen", "Open"), e.titel || "", e.text || "", (e.art === "aufgabe" ? "aufgaben:" : "tag:") + (e.datum || "")]);
    }

    // Klingelton: läuft in Schleife, bis jemand aus- oder schlummern drückt (höchstens uhr.klingelMinuten).
    readonly property string tonArt: Einstellungen.wert("uhr.ton", "sanft")
    readonly property string tonDatei: tonArt === "musik" && Einstellungen.wert("uhr.tonDatei", "") !== "" ? Einstellungen.wert("uhr.tonDatei", "").replace(/^~/, Quickshell.env("HOME")) : Quickshell.shellPath("klang/wecker/" + (["sanft", "glocke", "puls"].indexOf(tonArt) >= 0 ? tonArt : "sanft") + ".wav")
    function _klingle(titel, text) {
        Quickshell.execDetached(["hyprctl", "dispatch", "hl.dsp.dpms({ action = \"on\" })"]);
        Quickshell.execDetached(["notify-send", "-u", "critical", "-i", "alarm-symbolic", "-a", Sprache.t("Uhr", "Clock"), "--", titel, text]);
    }
    Process {
        id: ton
        running: wurzel.zustaendig && wurzel.klingelt.length > 0
        command: ["mpv", "--no-config", "--load-scripts=no", "--no-video", "--really-quiet", "--no-terminal", "--loop-playlist=inf", "--loop-file=inf", "--volume=" + Math.round(Math.max(10, Math.min(100, Einstellungen.wert("uhr.lautstaerke", 70)))), "--", wurzel.tonDatei]
    }
    Timer {
        // Niemand da: nach einer Weile still werden (Wecker schlummern, Timer aus).
        running: wurzel.zustaendig && wurzel.klingelt.length > 0
        interval: Math.max(1, Einstellungen.wert("uhr.klingelMinuten", 10)) * 60000
        onTriggered: {
            for (const k of wurzel.klingelt)
                k.art === "wecker" ? wurzel.schlummern(k.id) : wurzel.ausschalten(k.id);
        }
    }
}
