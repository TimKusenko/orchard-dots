pragma Singleton

import QtQuick
import Quickshell

// Farben, Schrift und Optik-Stufe.
Singleton {
    id: wurzel

    readonly property var stufen: ["schlicht", "weich", "glas", "glasplus"]
    readonly property string stufe: {
        const s = Einstellungen.wert("optik.stufe", "glas");
        return stufen.indexOf(s) >= 0 ? s : "weich";
    }
    readonly property bool glas: stufe === "glas" || stufe === "glasplus"
    readonly property bool dunkel: Einstellungen.wert("optik.modus", "dunkel") !== "hell"

    // Deckkraft der Flächen: ohne Weichzeichnen muss mehr Farbe decken, damit Text lesbar bleibt.
    // Dunkle Flächen auf hellem Bild (und umgekehrt) brauchen mehr. „Durchsichtigkeit" verschiebt das.
    property real bildHell: 0.4
    readonly property real gegensatz: dunkel ? bildHell : 1 - bildHell
    readonly property real klarheit: Math.max(0, Math.min(100, Einstellungen.wert("optik.durchsichtig", 50))) / 100
    readonly property real deckung: stufe === "schlicht" ? 0.97 : Math.max(0.3, Math.min(0.95, (stufe === "weich" ? 0.58 : 0.5) + (dunkel ? 0 : 0.12) + 0.3 * gegensatz + (0.5 - klarheit) * 0.5))

    readonly property color grund: dunkel ? "#17181c" : "#f5f5f8"
    readonly property color erhoben: dunkel ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(1, 1, 1, 0.62)
    readonly property color beruehrt: dunkel ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(0, 0, 0, 0.08)
    readonly property color linie: dunkel ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(0, 0, 0, 0.1)
    readonly property color glanz: dunkel ? Qt.rgba(1, 1, 1, 0.22) : Qt.rgba(1, 1, 1, 0.85)
    readonly property color text: dunkel ? "#f6f6f8" : "#16171a"
    readonly property color leise: dunkel ? Qt.rgba(0.96, 0.96, 0.98, 0.64) : Qt.rgba(0.09, 0.09, 0.1, 0.62)
    readonly property color warnung: dunkel ? "#ff6b62" : "#d0312a"
    readonly property color gut: dunkel ? "#57d18a" : "#1f8f52"

    // Akzent: aus dem Hintergrundbild („auto") oder fest gewählt. Farben.qml setzt ausBild.
    property color ausBild: Einstellungen.wert("optik.akzentFarbe", "#5b8def")
    readonly property color akzent: _lesbar(Einstellungen.wert("optik.akzent", "auto") === "auto" ? ausBild : Einstellungen.wert("optik.akzentFarbe", "#5b8def"))
    readonly property color aufAkzent: _hell(akzent) > 0.5 ? "#101114" : "#ffffff"

    readonly property string schrift: Einstellungen.wert("optik.schrift", "Inter")
    readonly property int klein: Math.max(9, gross - 2)
    readonly property int gross: Math.max(10, Math.min(22, Einstellungen.wert("optik.schriftGroesse", 13)))
    readonly property int rundung: Math.max(0, Math.min(36, Einstellungen.wert("optik.rundung", 18)))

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
