pragma Singleton

import QtQuick
import Quickshell

// Das Hintergrundbild und die Akzentfarbe daraus.
Singleton {
    id: wurzel

    readonly property string mitgeliefert: Quickshell.shellPath("bilder/standard.jpg")
    readonly property string gewaehlt: pfad(Einstellungen.wert("bild.datei", ""))
    property string kaputt: ""
    readonly property string datei: gewaehlt !== "" && gewaehlt !== kaputt ? gewaehlt : mitgeliefert
    readonly property url quelle: url(datei)

    function pfad(p) {
        return p.startsWith("~/") ? Quickshell.env("HOME") + p.slice(1) : p;
    }
    // Jeder Teil einzeln, damit Leerzeichen, # und ? in Dateinamen funktionieren.
    function url(p) {
        return p === "" ? "" : "file://" + p.split("/").map(encodeURIComponent).join("/");
    }

    ColorQuantizer {
        source: wurzel.quelle
        depth: 4
        rescaleSize: 64
        onColorsChanged: {
            if (colors.length === 0)
                return;
            let beste = null, punkte = -1, hell = 0;
            for (const c of colors) {
                hell += (0.3 * c.r + 0.59 * c.g + 0.11 * c.b) / colors.length;
                // Kräftig, aber weder fast schwarz noch fast weiß.
                const p = c.hslSaturation * (1 - Math.abs(c.hslLightness - 0.55) * 1.5);
                if (p > punkte) {
                    punkte = p;
                    beste = c;
                }
            }
            Optik.bildHell = hell;
            if (beste)
                Optik.ausBild = punkte > 0.04 ? beste : Einstellungen.wert("optik.akzentFarbe", "#5b8def");
        }
    }
}
