pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import "logic.js" as Logic

// Liest ~/.config/orchard/config.json live. Fehlt die Datei oder ist sie kaputt,
// gelten die Standardwerte aus logic.js.
Singleton {
    id: root

    property var data: Logic.defaults()
    readonly property var profile: Logic.profile(data.performance)

    function refresh() {
        let text = "";
        try {
            text = file.text();
        } catch (e) {
            text = "";
        }
        root.data = Logic.resolve(text);
    }

    FileView {
        id: file
        path: Quickshell.env("HOME") + "/.config/orchard/config.json"
        watchChanges: true
        printErrors: false
        onLoaded: root.refresh()
        onLoadFailed: root.data = Logic.defaults()
        onFileChanged: reload()
    }
}
