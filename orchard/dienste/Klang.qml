pragma Singleton

import QtQuick
import Quickshell

// Kurze Klänge der Oberfläche, abschaltbar. Im Login bleibt es still.
Singleton {
    id: wurzel

    readonly property bool an: Einstellungen.wert("klang.an", true) && Quickshell.env("XDG_SESSION_CLASS") !== "greeter"
    readonly property real laut: Math.max(0, Math.min(100, Einstellungen.wert("klang.lautstaerke", 35))) / 100
    readonly property var gruppen: ({
            klick: "klicks",
            an: "klicks",
            aus: "klicks",
            regler: "regler",
            mitteilung: "mitteilungen",
            fehler: "mitteilungen",
            entsperrt: "sperre"
        })
    property real _zuletzt: 0

    function spiele(name) {
        if (!an || laut <= 0 || !Einstellungen.wert("klang." + gruppen[name], true))
            return;
        // Schnelle Folgen (Regler ziehen) nicht zu einem Rauschen stapeln.
        const jetzt = Date.now();
        if (jetzt - _zuletzt < 70)
            return;
        _zuletzt = jetzt;
        Quickshell.execDetached(["pw-play", "--volume", laut.toFixed(2), Quickshell.shellPath("klang/" + name + ".wav")]);
    }
}
