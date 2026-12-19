pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Tastenkürzel: Vorgaben aus tasten.json, Änderungen in den Einstellungen. Hyprland liest die
// daraus erzeugte ~/.config/orchard/tasten.lua.
Singleton {
    id: wurzel

    property var liste: []
    readonly property var eigene: Einstellungen.wert("tasten", {})

    function taste(id) {
        return eigene[id] !== undefined ? eigene[id] : liste.find(t => t.id === id)?.taste ?? "";
    }
    function setze(id, neu) {
        const k = Object.assign({}, eigene);
        if (neu === null)
            delete k[id];
        else
            k[id] = neu;
        Einstellungen.setze("tasten", k);
    }
    function doppelt(id) {
        const t = _norm(taste(id));
        return t === "" ? null : liste.find(x => x.id !== id && _norm(taste(x.id)) === t) ?? null;
    }
    function _norm(t) {
        return t.toUpperCase().split("+").map(x => x.trim()).filter(x => x !== "").sort().join("+");
    }

    FileView {
        path: Quickshell.shellPath("tasten.json")
        blockLoading: true
        Component.onCompleted: wurzel.liste = JSON.parse(text())
    }
}
