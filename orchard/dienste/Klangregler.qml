pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Equalizer für den ganzen Rechner: 10 Bänder, Balance, Mono. Die Arbeit macht orchard-klang
// (PipeWire filter-chain als eigene Benutzer-Einheit, läuft nur, solange er an ist).
// Jede Änderung der Einstellungen wirkt sofort, egal wer sie macht (auch die Einstellungsseite).
Singleton {
    id: wurzel

    readonly property var frequenzen: [31, 62, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
    readonly property real grenze: 12
    readonly property bool an: Einstellungen.wert("klangregler.an", false) === true
    readonly property var gespeichert: _baender(Einstellungen.wert("klangregler.baender", []))
    readonly property real balance: Math.max(-1, Math.min(1, Einstellungen.wert("klangregler.balance", 0)))
    readonly property bool mono: Einstellungen.wert("klangregler.mono", false) === true
    readonly property var eigene: Einstellungen.wert("klangregler.eigene", []).filter(v => v && typeof v.name === "string" && Array.isArray(v.baender))
    // Während man zieht, gilt der Entwurf; beim Loslassen wird er gespeichert.
    property var entwurf: null
    readonly property var baender: entwurf ?? gespeichert
    property int zuschauer: 0 // offene Equalizer-Ansichten: dann bleibt ein Live-Kanal offen
    property string meldung: ""

    readonly property var vorlagen: [
        { id: "flach", de: "Flach", en: "Flat", b: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0] },
        { id: "bass", de: "Bass", en: "Bass", b: [6, 5, 4, 2, 0, 0, 0, 0, 0, 0] },
        { id: "stimme", de: "Stimme", en: "Voice", b: [-4, -3, -1, 1, 3, 4, 3, 1, 0, -1] },
        { id: "hoehen", de: "Höhen", en: "Treble", b: [0, 0, 0, 0, 0, 1, 2, 4, 5, 6] },
        { id: "nacht", de: "Nacht", en: "Night", b: [-5, -3, -1, 0, 1, 2, 1, 0, -2, -4] },
        { id: "rock", de: "Rock", en: "Rock", b: [4, 3, 1, -1, -2, 0, 2, 3, 4, 4] },
        { id: "klassik", de: "Klassik", en: "Classical", b: [3, 2, 1, 0, 0, 0, -1, 1, 2, 3] }
    ]
    // Welche Vorlage passt gerade? "" = eigene Einstellung ohne Namen.
    readonly property string vorlage: {
        const gleich = b => b.every((v, i) => Math.abs(v - baender[i]) < 0.05);
        const v = vorlagen.find(v => gleich(v.b));
        if (v)
            return v.id;
        const e = eigene.find(e => gleich(_baender(e.baender)));
        return e ? "eigen:" + e.name : "";
    }

    function _baender(l) {
        const b = [];
        for (let i = 0; i < 10; i++)
            b.push(Math.max(-grenze, Math.min(grenze, Number(Array.isArray(l) ? l[i] : 0) || 0)));
        return b;
    }
    function _zustand(b) {
        return { baender: b ?? baender, balance: balance, mono: mono };
    }
    function schalte(neu) {
        Einstellungen.setze("klangregler.an", neu === true);
    }
    // Ein Band ziehen: sofort hörbar, gespeichert erst mit lasseLos().
    function ziehe(i, db) {
        const b = baender.slice();
        b[i] = Math.round(Math.max(-grenze, Math.min(grenze, db)) * 2) / 2;
        entwurf = b;
        if (an && live.running)
            live.write(JSON.stringify(_zustand(b)) + "\n");
    }
    function lasseLos() {
        if (entwurf !== null)
            Einstellungen.setze("klangregler.baender", entwurf);
        entwurf = null;
    }
    function nimmVorlage(id) {
        const v = vorlagen.find(v => v.id === id);
        const e = id.startsWith("eigen:") ? eigene.find(e => "eigen:" + e.name === id) : null;
        if (v || e)
            Einstellungen.setze("klangregler.baender", v ? v.b : _baender(e.baender));
        if (!an)
            schalte(true);
    }
    function speichere(name) {
        name = name.trim().slice(0, 24);
        if (name === "")
            return;
        Einstellungen.setze("klangregler.eigene", eigene.filter(e => e.name !== name).concat([{ name: name, baender: baender }]));
    }
    function vergiss(name) {
        Einstellungen.setze("klangregler.eigene", eigene.filter(e => e.name !== name));
    }
    function setzeBalance(v) {
        Einstellungen.setze("klangregler.balance", Math.round(Math.max(-1, Math.min(1, v)) * 20) / 20);
    }
    function setzeMono(v) {
        Einstellungen.setze("klangregler.mono", v === true);
    }
    // Antwort der ganzen Kurve in dB bei f (für die Zeichnung), wie im Filter (RBJ-Glocke, Q 1,41).
    function antwort(f, b) {
        let s = 0;
        const fs = 48000, z = 2 * Math.PI * f / fs;
        for (let i = 0; i < 10; i++) {
            const g = b[i];
            if (Math.abs(g) < 0.01)
                continue;
            const a = Math.pow(10, g / 40), w0 = 2 * Math.PI * frequenzen[i] / fs, al = Math.sin(w0) / 2.82, c = Math.cos(w0);
            const b0 = 1 + al * a, b1 = -2 * c, b2 = 1 - al * a, a0 = 1 + al / a, a2 = 1 - al / a;
            // |B(e^-jz)|² / |A(e^-jz)|²
            const re = (x0, x1, x2) => x0 + x1 * Math.cos(z) + x2 * Math.cos(2 * z), im = (x1, x2) => -(x1 * Math.sin(z) + x2 * Math.sin(2 * z));
            const zaehler = re(b0, b1, b2) ** 2 + im(b1, b2) ** 2, nenner = re(a0, b1, a2) ** 2 + im(b1, a2) ** 2;
            s += 10 * Math.log10(zaehler / nenner);
        }
        return s;
    }

    // Jede gespeicherte Änderung (auch aus einem anderen Programm) anwenden; kurz gesammelt.
    onAnChanged: anwenden.restart()
    onGespeichertChanged: anwenden.restart()
    onBalanceChanged: anwenden.restart()
    onMonoChanged: anwenden.restart()
    Component.onCompleted: if (an)
        anwenden.restart()

    Timer {
        id: anwenden
        interval: 120
        onTriggered: {
            if (!Einstellungen.bereit)
                return restart();
            ruf.command = ["orchard-klang", wurzel.an ? "an" : "aus"];
            ruf.eingabe = JSON.stringify(wurzel._zustand(wurzel.gespeichert));
            if (ruf.running)
                ruf.nochmal = true;
            else
                ruf.running = true;
        }
    }
    Process {
        id: ruf
        property string eingabe: ""
        property bool nochmal: false
        property bool warAn: false
        stdinEnabled: true
        onStarted: {
            write(eingabe);
            stdinEnabled = false;
        }
        stdout: SplitParser {
            onRead: z => {
                try {
                    const o = JSON.parse(z);
                    if (o.fehler !== undefined)
                        wurzel.meldung = Sprache.t(o.fehler, o.error);
                    else {
                        ruf.warAn = o.laeuft === true;
                        wurzel.meldung = "";
                    }
                } catch (e) {}
            }
        }
        onExited: {
            stdinEnabled = true;
            if (nochmal) {
                nochmal = false;
                anwenden.restart();
            }
        }
    }
    // Live-Kanal, solange ein Equalizer offen und an ist: Ziehen ohne Prozess je Bewegung.
    Process {
        id: live
        command: ["orchard-klang", "live"]
        running: wurzel.an && wurzel.zuschauer > 0 && ruf.warAn
        stdinEnabled: true
    }
}
