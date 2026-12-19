pragma Singleton

import QtQuick
import Quickshell
import qs.dienste

// Alle Karten für Übersicht und Schreibtisch. Eine neue Karte: Datei Karte<Name>.qml und eine Zeile hier.
// h: Höhe in Einheiten (1 = 112 px, 2 = 234 px). Breite ist immer gleich.
Singleton {
    readonly property int breite: 250
    readonly property int einheit: 112
    readonly property int luecke: 10
    readonly property var alle: [
        { id: "uhr", h: 1, symbol: "schedule", de: "Uhr", en: "Clock" },
        { id: "kalender", h: 2, symbol: "calendar_month", de: "Kalender", en: "Calendar" },
        { id: "wetter", h: 1, symbol: "partly_cloudy_day", de: "Wetter", en: "Weather" },
        { id: "musik", h: 2, symbol: "music_note", de: "Musik", en: "Music" },
        { id: "system", h: 2, symbol: "monitoring", de: "System", en: "System" },
        { id: "notizen", h: 1, symbol: "sticky_note_2", de: "Notizen", en: "Notes" },
        { id: "timer", h: 1, symbol: "timer", de: "Timer", en: "Timer" },
        { id: "akku", h: 1, symbol: "battery_full", de: "Akku", en: "Battery" },
        { id: "geraete", h: 1, symbol: "dns", de: "Geräte", en: "Devices" }
    ]

    function karte(id) {
        return alle.find(k => k.id === id) ?? null;
    }
    function hoehe(id) {
        const h = karte(id)?.h ?? 1;
        return h * einheit + (h - 1) * luecke;
    }
    function quelle(id) {
        return karte(id) ? Qt.resolvedUrl("Karte" + id[0].toUpperCase() + id.slice(1) + ".qml") : "";
    }
    // Jede Karte kommt in die Spalte, die gerade am kürzesten ist.
    function ordne(ids, spalten) {
        const voll = new Array(spalten).fill(0);
        const l = [];
        for (const id of ids) {
            const k = karte(id);
            if (!k || l.some(x => x.id === id))
                continue;
            const s = voll.indexOf(Math.min(...voll));
            l.push({ id: id, x: s * (breite + luecke), y: voll[s] * (einheit + luecke), hoehe: hoehe(id) });
            voll[s] += k.h;
        }
        return { teile: l, hoehe: Math.max(0, ...voll) * (einheit + luecke) - luecke };
    }
}
