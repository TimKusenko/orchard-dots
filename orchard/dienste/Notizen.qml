pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Ein Zettel für Übersicht und Schreibtisch: ~/.local/share/orchard/notizen.txt
Singleton {
    id: wurzel

    property string text: ""

    function setze(t) {
        text = t;
        speichern.restart();
    }
    Timer {
        id: speichern
        interval: 600
        onTriggered: datei.setText(wurzel.text)
    }
    FileView {
        id: datei
        path: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/orchard/notizen.txt"
        blockLoading: true
        atomicWrites: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: if (!speichern.running)
            wurzel.text = text()
    }
}
