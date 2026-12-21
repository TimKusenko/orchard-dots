pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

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
            entsperrt: "sperre",
            sperren: "sperre",
            laden: "geraete",
            foto: "geraete",
            papierkorb: "klicks"
        })
    // Klänge ohne eigene Datei leihen sich eine vorhandene.
    readonly property var datei: ({ papierkorb: "aus" })
    readonly property var arten: ["holz", "glas", "weich"]
    readonly property string art: {
        const a = Einstellungen.wert("klang.art", "holz");
        return arten.indexOf(a) >= 0 ? a : "holz";
    }
    // Beim Umstellen gleich vorspielen.
    property string _vorher: ""
    onArtChanged: {
        if (_vorher !== "")
            spiele("mitteilung");
        _vorher = art;
    }
    Component.onCompleted: _vorher = art
    property real _zuletzt: 0

    function spiele(name) {
        if (!an || laut <= 0 || !gruppen[name] || !Einstellungen.wert("klang." + gruppen[name], true))
            return;
        // Schnelle Folgen (Regler ziehen) nicht zu einem Rauschen stapeln.
        const jetzt = Date.now();
        if (jetzt - _zuletzt < 70)
            return;
        _zuletzt = jetzt;
        Quickshell.execDetached(["pw-play", "--volume", laut.toFixed(2), Quickshell.shellPath("klang/" + art + "/" + (datei[name] ?? name) + ".wav")]);
    }
    IpcHandler {
        target: "klang"
        function spiele(name: string): void {
            if (wurzel.gruppen[name])
                wurzel.spiele(name);
        }
    }
}
