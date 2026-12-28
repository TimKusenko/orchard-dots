pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "tageszeit.js" as Tageszeit

// Farben, Schrift und Optik-Stufe.
Singleton {
    id: wurzel

    // optik.material: glas (Stufe wie unten) oder farbe: alle Flächen deckend in der gewählten Flächenfarbe,
    // ohne Weichzeichnen – spart Leistung. Im Modus Farbe gilt die Stufe „schlicht".
    readonly property var materialien: ["glas", "farbe"]
    readonly property string material: Einstellungen.wert("optik.material", "glas") === "farbe" ? "farbe" : "glas"
    readonly property bool farbig: material === "farbe"
    readonly property var stufen: ["schlicht", "weich", "glas", "glasplus"]
    readonly property string stufe: {
        if (farbig)
            return "schlicht";
        const s = Einstellungen.wert("optik.stufe", "glas");
        return stufen.indexOf(s) >= 0 ? s : "weich";
    }
    // Mehr Kontrast: kräftigere Linien und leise Texte, Glas deckt mehr.
    readonly property bool kontrast: Einstellungen.wert("optik.kontrast", false) === true
    readonly property bool glas: stufe === "glas" || stufe === "glasplus"
    // optik.modus: hell, dunkel oder automatisch (nach Sonnenauf-/untergang am Wetter-Ort, sonst 7–19 Uhr).
    readonly property string modus: Einstellungen.wert("optik.modus", "dunkel")
    readonly property bool automatisch: modus === "automatisch"
    readonly property bool dunkel: automatisch ? Tageszeit.dunkel(_jetzt, Tageszeit.sonne(_wetter, _jetzt.getTime())) : modus !== "hell"
    property date _jetzt: new Date()
    property var _wetter: null
    // Jede Minute nachsehen, nur im Modus automatisch.
    Timer {
        interval: 60000
        running: wurzel.automatisch
        repeat: true
        triggeredOnStart: true
        onTriggered: wurzel._jetzt = new Date()
    }
    // Die Sonnenzeiten schreibt der Wetterdienst der Shell; hier nur lesen, damit Programme ihn nicht mitladen.
    FileView {
        path: wurzel.automatisch ? Einstellungen.zustandOrdner + "/wetter.json" : ""
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                wurzel._wetter = JSON.parse(text());
            } catch (e) {
                wurzel._wetter = null;
            }
        }
        onLoadFailed: wurzel._wetter = null
    }

    // Deckkraft der Flächen: ohne Weichzeichnen muss mehr Farbe decken, damit Text lesbar bleibt.
    // Dunkle Flächen auf hellem Bild (und umgekehrt) brauchen mehr. „Durchsichtigkeit" verschiebt das.
    property real bildHell: 0.4
    readonly property real gegensatz: dunkel ? bildHell : 1 - bildHell
    function _teil(name, vorgabe, bis) {
        return Math.max(0, Math.min(bis ?? 100, Einstellungen.wert("optik." + name, vorgabe))) / 100;
    }
    readonly property real klarheit: _teil("durchsichtig", 65)
    readonly property real deckung: farbig ? 1 : kontrast ? Math.max(0.82, _deckung) : _deckung
    readonly property real _deckung: stufe === "schlicht" ? 0.97 : Math.max(0.08, Math.min(0.97, 0.96 - 0.86 * klarheit + (stufe === "weich" ? 0.14 : 0) + 0.4 * (gegensatz - 0.4)))
    // Deckkraft je Flächenart: [Untergrenze, Zuschlag]. Der Regler wirkt überall gleich stark,
    // die Untergrenze hält nur Text lesbar. Vorschau und System rechnen beide hiermit.
    readonly property var _arten: ({ panel: [0.08, 0], leiste: [0.4, 0.12], fenster: [0.45, 0.18], dock: [0.3, 0], menue: [0.5, 0.06], liste: [0.6, 0], sperre: [0.3, 0], banner: [0.35, 0.08] })
    function decke(art) {
        if (farbig)
            return 1;
        const a = _arten[art] || _arten.panel;
        return Math.max(a[0], Math.min(0.97, deckung + a[1]));
    }

    // Glas: alles einzeln einstellbar (Einstellungen → Glas).
    readonly property real brechung: _teil("brechung", 45)
    readonly property real glanzStaerke: _teil("glanz", 55) * 2
    readonly property real saettigung: _teil("saettigung", 135, 250)
    readonly property real farbton: _teil("farbton", 8) * 0.6
    // Je kleiner das Bild, desto weicher das Glas.
    readonly property size bildMass: {
        const b = Math.round(420 * Math.pow(20 / 420, _teil("unschaerfe", 55)));
        return Qt.size(b, Math.max(8, Math.round(b * 9 / 16)));
    }

    readonly property color grund: farbig ? flaeche : dunkel ? "#17181c" : "#f5f5f8"
    // Flächenfarbe im Modus Farbe: je Modus eine eigene, so begrenzt, dass Text immer lesbar bleibt,
    // auf Wunsch mit der Akzentfarbe getönt.
    readonly property color flaeche: {
        const f = flaecheLesbar(Einstellungen.wert(dunkel ? "optik.flaecheDunkel" : "optik.flaecheHell", dunkel ? "#1c1d22" : "#f3f2f7"), dunkel);
        const t = 0.3 * _teil("flaecheToenung", 0);
        return Qt.rgba(f.r * (1 - t) + akzent.r * t, f.g * (1 - t) + akzent.g * t, f.b * (1 - t) + akzent.b * t, 1);
    }
    function flaecheLesbar(c, d) {
        const q = Qt.color(c);
        const h = q.hslHue < 0 ? 0 : q.hslHue;
        return d ? Qt.hsla(h, Math.min(0.6, q.hslSaturation), Math.min(0.26, q.hslLightness), 1) : Qt.hsla(h, Math.min(0.8, q.hslSaturation), Math.max(0.86, q.hslLightness), 1);
    }
    // Tönung des Glases: ein Hauch der Bildfarbe, damit sie nicht kalt wirkt.
    readonly property color glasGrund: {
        if (farbig)
            return grund;
        // Ohne Glas trägt die Fläche mehr von der Bildfarbe, damit sie nicht grau wirkt.
        const m = glas ? (dunkel ? 0.12 : 0.05) : (dunkel ? 0.05 : 0.03);
        return Qt.rgba(grund.r * (1 - m) + ausBild.r * m, grund.g * (1 - m) + ausBild.g * m * 0.8, grund.b * (1 - m) + ausBild.b * m, 1);
    }
    readonly property real _karte: _teil("karten", 45) * 2
    readonly property color erhoben: dunkel ? Qt.rgba(1, 1, 1, 0.09 * _karte) : Qt.rgba(1, 1, 1, Math.min(0.9, 0.55 * _karte))
    readonly property color kartenLinie: kontrast ? (dunkel ? Qt.rgba(1, 1, 1, 0.24) : Qt.rgba(0, 0, 0, 0.2)) : !glas ? (dunkel ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.06)) : dunkel ? Qt.rgba(1, 1, 1, 0.1 * glanzStaerke) : Qt.rgba(1, 1, 1, Math.min(1, 0.6 * glanzStaerke))
    readonly property color beruehrt: dunkel ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(0, 0, 0, 0.08)
    readonly property color linie: dunkel ? Qt.rgba(1, 1, 1, kontrast ? 0.3 : 0.13) : Qt.rgba(0, 0, 0, kontrast ? 0.26 : 0.1)
    readonly property color glanz: dunkel ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.85)
    readonly property color text: kontrast ? (dunkel ? "#ffffff" : "#000000") : dunkel ? "#f6f6f8" : "#16171a"
    readonly property color leise: dunkel ? Qt.rgba(0.96, 0.96, 0.98, kontrast ? 0.84 : 0.64) : Qt.rgba(0.09, 0.09, 0.1, kontrast ? 0.82 : 0.62)
    readonly property color warnung: dunkel ? "#ff6b62" : "#d0312a"
    readonly property color gut: dunkel ? "#57d18a" : "#1f8f52"
    readonly property color vorsicht: dunkel ? "#f2c14e" : "#a86b00" // gelb: „geht, mit Einschränkungen“ (Ampel, Sterne)

    // Akzent: aus dem Hintergrundbild („auto") oder fest gewählt. Farben.qml setzt ausBild.
    property color ausBild: Einstellungen.wert("optik.akzentFarbe", "#5b8def")
    readonly property color akzent: _lesbar(Einstellungen.wert("optik.akzent", "auto") === "auto" ? ausBild : Einstellungen.wert("optik.akzentFarbe", "#5b8def"))
    readonly property color aufAkzent: _hell(akzent) > 0.5 ? "#101114" : "#ffffff"

    readonly property string schrift: Einstellungen.wert("optik.schrift", "Inter") || "Inter"
    // Große Titel; leer heißt wie die Oberfläche. Feste Breite ist dieselbe wie im Terminal.
    readonly property string schriftKopf: Einstellungen.wert("optik.schriftKopf", "") || schrift
    readonly property string schriftFest: Einstellungen.wert("terminal.schrift", "JetBrainsMono Nerd Font") || "monospace"
    readonly property int klein: Math.max(9, gross - 2)
    readonly property int gross: Math.max(10, Math.min(22, Einstellungen.wert("optik.schriftGroesse", 13)))
    readonly property int rundung: Math.max(0, Math.min(48, Einstellungen.wert("optik.rundung", 26)))
    readonly property int kartenRundung: rundung < 8 ? rundung : Math.round(rundung * 0.72)

    function _hell(c) {
        const k = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
        // Wurzel: Helligkeit, wie das Auge sie sieht, statt der linearen Lichtmenge.
        return Math.sqrt(0.2126 * k(c.r) + 0.7152 * k(c.g) + 0.0722 * k(c.b));
    }

    // Graue, zu dunkle oder zu helle Bildfarben so verschieben, dass sie auf den Flächen sichtbar sind.
    function _lesbar(c) {
        const q = Qt.color(c);
        const h = q.hslHue < 0 ? 0.6 : q.hslHue;
        const s = Math.min(0.9, Math.max(0.45, q.hslSaturation));
        const l = dunkel ? Math.min(0.74, Math.max(0.6, q.hslLightness)) : Math.min(0.5, Math.max(0.36, q.hslLightness));
        return Qt.hsla(h, s, l, 1);
    }
}
