pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Zustand der eigenen Geräte, wie ihn der Wächter der Infrastruktur zuletzt aufgeschrieben hat.
Singleton {
    id: wurzel

    readonly property bool an: Einstellungen.wert("infrastruktur.an", false)
    property var liste: []
    property var fern: null // läuft gerade ein Fernzugriff? {adresse, bis, verbunden}
    onAnChanged: if (!an)
        liste = []
    property real zeit: 0
    readonly property var warnungen: liste.reduce((l, g) => l.concat((g.warnungen ?? []).map(w => ({ geraet: g.name, text: typeof w === "string" ? w : Sprache.t(w.de ?? "", w.en ?? "") }))), [])

    IpcHandler {
        target: "fernzugriff"
        function neu(): void {
            fernDatei.reload();
        }
    }
    FileView {
        id: fernDatei
        path: Quickshell.env("XDG_RUNTIME_DIR") + "/orchard-fernzugriff/stand.json"
        printErrors: false
        onLoaded: {
            try {
                wurzel.fern = JSON.parse(text());
            } catch (e) {
                wurzel.fern = null;
            }
        }
        onLoadFailed: wurzel.fern = null
    }
    // Falls der Dienst hart beendet wurde und nichts mehr melden konnte.
    Timer {
        interval: 60000
        running: wurzel.fern !== null
        repeat: true
        onTriggered: fernDatei.reload()
    }
    LazyLoader {
        active: wurzel.an
        FileView {
            path: Einstellungen.zustandOrdner + "/infrastruktur.json"
            watchChanges: true
            printErrors: false
            onFileChanged: reload()
            onLoaded: {
                try {
                    const o = JSON.parse(text());
                    wurzel.liste = Array.isArray(o.geraete) ? o.geraete : [];
                    wurzel.zeit = o.zeit ?? 0;
                } catch (e) {}
            }
        }
    }
}
