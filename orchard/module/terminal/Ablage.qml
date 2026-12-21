import QtQuick
import Quickshell.Io

// Eine erzeugte Datei: schreibt nur, wenn sich wirklich etwas geändert hat.
FileView {
    blockLoading: true
    blockWrites: true
    atomicWrites: true
    printErrors: false
    onSaveFailed: console.warn("Datei für das Terminal lässt sich nicht schreiben:", path)

    function lege(inhalt) {
        if (inhalt !== text())
            setText(inhalt);
    }
}
