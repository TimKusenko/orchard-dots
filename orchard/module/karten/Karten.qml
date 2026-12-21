pragma Singleton

import QtQuick
import Quickshell
import qs.dienste

// Alle Karten für Übersicht und Schreibtisch. Eine neue Karte: Datei Karte<Name>.qml und eine Zeile hier.
// h: Höhe in Einheiten (1 = 112 px, 2 = 234 px), px: eigene Höhe. Breite ist immer gleich.
// Hat die Karte selbst eine implicitHeight, richtet sich der Bildschirmrand danach.
Singleton {
    readonly property int breite: 250
    readonly property int einheit: 112
    readonly property int luecke: 10
    readonly property var alle: [
        { id: "aktualisierung", h: 1, symbol: "system_update_alt", de: "Updates", en: "Updates" },
        { id: "uhr", h: 1, symbol: "schedule", de: "Uhr", en: "Clock" },
        { id: "kalender", h: 2, symbol: "calendar_month", de: "Kalender", en: "Calendar" },
        { id: "wetter", h: 1, symbol: "partly_cloudy_day", de: "Wetter", en: "Weather" },
        { id: "musik", h: 2, symbol: "music_note", de: "Musik", en: "Music" },
        { id: "system", h: 2, symbol: "monitoring", de: "System", en: "System" },
        { id: "notizen", h: 1, symbol: "sticky_note_2", de: "Notizen", en: "Notes" },
        { id: "timer", h: 1, symbol: "timer", de: "Timer", en: "Timer" },
        { id: "akku", px: 158, symbol: "battery_full", de: "Akku", en: "Battery" },
        { id: "wlan", px: 234, symbol: "wifi", de: "WLAN", en: "Wi-Fi" },
        { id: "bluetooth", px: 142, symbol: "bluetooth", de: "Bluetooth", en: "Bluetooth" },
        { id: "ton", px: 112, symbol: "volume_up", de: "Ton", en: "Sound" },
        { id: "helligkeit", px: 112, symbol: "light_mode", de: "Helligkeit", en: "Brightness" },
        { id: "mitteilungen", px: 196, symbol: "notifications", de: "Mitteilungen", en: "Notifications" },
        { id: "schalter", px: 148, symbol: "toggle_on", de: "Schalter", en: "Toggles" },
        { id: "assistent", h: 2, symbol: "auto_awesome", de: "Assistent", en: "Assistant" },
        { id: "geraete", h: 1, symbol: "dns", de: "Geräte", en: "Devices" }
    ]

    function karte(id) {
        return alle.find(k => k.id === id) ?? null;
    }
    function hoehe(id) {
        const k = karte(id), h = k?.h ?? 1;
        return k?.px ?? h * einheit + (h - 1) * luecke;
    }
    // Erster freier Platz auf dem Schreibtisch, als Anteil der freien Fläche wie in Widgets.qml.
    function platz(id, liste) {
        const b = Quickshell.screens[0].width, h = Quickshell.screens[0].height;
        const oben = Flaechen.obenBelegt + 10;
        const frei = Math.max(1, b - breite - 20), freiH = k => Math.max(1, h - hoehe(k) - oben - 10);
        const da = liste.filter(w => karte(w.id)).map(w => ({ x: w.x * frei, y: w.y * freiH(w.id), h: hoehe(w.id) }));
        const eigen = hoehe(id);
        for (let x = 0; x <= frei; x += breite + luecke)
            for (let y = 0; y <= freiH(id); y += luecke)
                if (da.every(w => x >= w.x + breite + 5 || w.x >= x + breite + 5 || y >= w.y + w.h + 5 || w.y >= y + eigen + 5))
                    return { id: id, x: x / frei, y: y / freiH(id) };
        return { id: id, x: 0.5, y: 0.5 };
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
            l.push({ id: id, x: s * (breite + luecke), y: voll[s], hoehe: hoehe(id) });
            voll[s] += hoehe(id) + luecke;
        }
        return { teile: l, hoehe: Math.max(0, Math.max(0, ...voll) - luecke) };
    }
}
