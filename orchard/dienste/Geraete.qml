pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Zustand der eigenen Geräte, wie ihn der Wächter der Infrastruktur zuletzt aufgeschrieben hat.
Singleton {
    id: wurzel

    readonly property bool an: Einstellungen.wert("infrastruktur.an", false)
    property var liste: []
    property real zeit: 0
    readonly property var warnungen: liste.reduce((l, g) => l.concat((g.warnungen ?? []).map(w => ({ geraet: g.name, text: typeof w === "string" ? w : Sprache.t(w.de ?? "", w.en ?? "") }))), [])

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
