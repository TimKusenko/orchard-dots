pragma Singleton

import QtQuick
import Quickshell
import qs.dienste

// Katalog der Leiste. Ein neuer Baustein: eine Zeile hier und, wenn er mehr als ein Knopf ist, teile/Teil<Datei>.qml.
// flaeche: was ein Klick öffnet. braucht: Einstellung, ohne die er nicht erscheint. rang: je kleiner, desto früher
// weicht er, wenn der Platz nicht reicht. mehrfach: darf öfter vorkommen („abstand", „abstand:1" …).
Singleton {
    id: wurzel

    readonly property var alle: [
        { id: "menue", symbol: "potted_plant", de: "Systemmenü", en: "System menu", flaeche: "ausschalten", rang: 60 },
        { id: "programme", symbol: "apps", de: "Programme", en: "Apps", flaeche: "programme", braucht: "programme.an", rang: 50 },
        { id: "suche", symbol: "search", de: "Suche", en: "Search", flaeche: "suche", braucht: "suche.an", rang: 52 },
        { id: "assistent", symbol: "auto_awesome", de: "Assistent", en: "Assistant", flaeche: "assistent", braucht: "assistent.an", rang: 30, hde: "Erscheint, sobald der Assistent eingeschaltet ist.", hen: "Appears once the assistant is turned on." },
        { id: "arbeitsflaechen", symbol: "view_carousel", de: "Arbeitsflächen", en: "Workspaces", datei: "Arbeitsflaechen", rang: 80 },
        { id: "appmenue", symbol: "menu", de: "Menüleiste des Programms", en: "App menu bar", datei: "Appmenue", rang: 85, hde: "Name des Programms im Vordergrund und seine Menüs (Ablage, Bearbeiten, Darstellung, Fenster, Hilfe).", hen: "Name of the app in front and its menus (File, Edit, View, Window, Help)." },
        { id: "titel", symbol: "web_asset", de: "Aktuelles Programm", en: "Current app", datei: "Titel", rang: 5 },
        { id: "medien", symbol: "music_note", de: "Musik", en: "Music", datei: "Medien", rang: 25, hde: "Erscheint, sobald etwas läuft.", hen: "Appears once something is playing." },
        { id: "uhr", symbol: "schedule", de: "Uhr", en: "Clock", datei: "Uhr", rang: 95 },
        { id: "datum", symbol: "calendar_today", de: "Datum", en: "Date", datei: "Datum", rang: 45 },
        { id: "wetter", symbol: "partly_cloudy_day", de: "Wetter", en: "Weather", datei: "Wetter", rang: 35, hde: "Erscheint, sobald das Wetter geladen ist.", hen: "Appears once the weather has loaded." },
        { id: "timer", symbol: "timer", de: "Timer", en: "Timer", datei: "Timer", rang: 70, hde: "Erscheint, solange ein Timer läuft.", hen: "Appears while a timer is running." },
        { id: "auslastung", symbol: "monitoring", de: "Auslastung", en: "System load", datei: "Auslastung", rang: 20 },
        { id: "aktualisierung", symbol: "system_update_alt", de: "Updates", en: "Updates", datei: "Aktualisierung", rang: 62, hde: "Erscheint, sobald Updates da sind.", hen: "Appears once updates are available." },
        { id: "tray", symbol: "widgets", de: "Symbole von Programmen", en: "App indicators", datei: "Tray", rang: 40, hde: "Erscheint, wenn ein Programm ein Symbol zeigt.", hen: "Appears when an app shows an indicator." },
        { id: "geraete", symbol: "dns", de: "Geräte-Warnungen", en: "Device warnings", datei: "Geraete", rang: 75, hde: "Erscheint, wenn ein Gerät etwas meldet.", hen: "Appears when a device reports something." },
        { id: "fern", symbol: "screen_share", de: "Fernzugriff", en: "Remote access", datei: "Fern", rang: 100, hde: "Erscheint bei laufendem Fernzugriff immer, auch wenn er hier fehlt.", hen: "Always appears during remote access, even if it is not listed here." },
        { id: "netz", symbol: "wifi", de: "Netzwerk", en: "Network", datei: "Netz", rang: 65 },
        { id: "bluetooth", symbol: "bluetooth", de: "Bluetooth", en: "Bluetooth", datei: "Bluetooth", rang: 33, hde: "Erscheint, wenn der Computer Bluetooth hat.", hen: "Appears if this computer has Bluetooth." },
        { id: "ton", symbol: "volume_up", de: "Ton", en: "Sound", datei: "Ton", rang: 64 },
        { id: "helligkeit", symbol: "light_mode", de: "Helligkeit", en: "Brightness", datei: "Helligkeit", rang: 28, hde: "Erscheint, wenn sich der Bildschirm regeln lässt.", hen: "Appears if the screen can be dimmed." },
        { id: "akku", symbol: "battery_full", de: "Akku", en: "Battery", datei: "Akku", rang: 72, hde: "Erscheint nur auf Laptops.", hen: "Appears on laptops only." },
        { id: "tastatur", symbol: "keyboard", de: "Tastatursprache", en: "Keyboard layout", datei: "Tastatur", rang: 22 },
        { id: "ruhe", symbol: "do_not_disturb_on", de: "Nicht stören", en: "Do not disturb", datei: "Schalter", rang: 27 },
        { id: "nachtlicht", symbol: "nightlight", de: "Nachtlicht", en: "Night light", datei: "Schalter", rang: 26 },
        { id: "mitteilungen", symbol: "notifications", de: "Mitteilungen", en: "Notifications", datei: "Mitteilungen", rang: 55 },
        { id: "schnellzugriff", symbol: "tune", de: "Schnellzugriff", en: "Quick access", datei: "Schnellzugriff", rang: 90 },
        { id: "bild", symbol: "wallpaper", de: "Hintergrundbild", en: "Wallpaper", flaeche: "bilder", rang: 24 },
        { id: "einstellungen", symbol: "settings", de: "Einstellungen", en: "Settings", flaeche: "einstellungen", rang: 48 },
        { id: "ausschalten", symbol: "power_settings_new", de: "Ausschalten", en: "Power", flaeche: "ausschalten", rang: 49 },
        { id: "abstand", symbol: "space_bar", de: "Abstand", en: "Space", datei: "Abstand", rang: 1, mehrfach: true, nackt: true },
        { id: "trenner", symbol: "horizontal_rule", de: "Trenner", en: "Divider", datei: "Trenner", rang: 2, mehrfach: true, nackt: true }
    ]

    // Vorgaben, falls standard.json einen Wert nicht kennt.
    readonly property var vorgabe: ({
            links: ["menue", "appmenue", "arbeitsflaechen", "medien"],
            mitte: ["uhr", "datum", "timer", "wetter"],
            rechts: ["tray", "aktualisierung", "geraete", "fern", "auslastung", "netz", "bluetooth", "ton", "akku", "suche", "assistent", "mitteilungen"],
            form: "inseln",
            lage: "oben",
            abstand: 8,
            lueckeBausteine: 5,
            ausblenden: "automatisch",
            grund: true,
            farbig: true,
            beschriftung: true,
            aufklapper: true,
            arbeitsflaechen: 5,
            arbeitsflaechenStil: "punkte",
            uhrStil: "zeile",
            sekunden: false,
            datumFormat: "kurz",
            titelLaenge: 200
        })
    readonly property var seiten: [["links", "Links", "Left"], ["mitte", "Mitte", "Centre"], ["rechts", "Rechts", "Right"]]

    // Fertige Zusammenstellungen. Was eine Vorlage nicht nennt, bleibt, wie es ist.
    readonly property var vorlagen: [
        { id: "inseln", de: "Inseln", en: "Islands", werte: { form: "inseln", links: vorgabe.links, mitte: vorgabe.mitte, rechts: vorgabe.rechts, farbig: true, beschriftung: true, grund: true, arbeitsflaechenStil: "punkte", uhrStil: "zeile", datumFormat: "kurz" } },
        { id: "alles", de: "Alles im Blick", en: "Everything", werte: { form: "voll", links: ["menue", "appmenue", "arbeitsflaechen", "medien"], mitte: ["uhr", "datum", "timer", "wetter"], rechts: ["tray", "geraete", "fern", "auslastung", "tastatur", "netz", "bluetooth", "ton", "helligkeit", "akku", "suche", "einstellungen", "mitteilungen"], farbig: true, beschriftung: true, grund: true, arbeitsflaechenStil: "zahlen", uhrStil: "gestapelt", datumFormat: "kurz" } },
        { id: "schlicht", de: "Schlicht", en: "Simple", werte: { form: "voll", links: ["menue", "appmenue"], mitte: ["datum", "uhr"], rechts: ["tray", "geraete", "fern", "timer", "suche", "schnellzugriff"], farbig: false, beschriftung: false, grund: true, arbeitsflaechenStil: "striche", uhrStil: "zeile", datumFormat: "kurz" } },
        { id: "ruhig", de: "Konzentriert", en: "Focused", werte: { form: "pillen", links: ["arbeitsflaechen"], mitte: ["uhr"], rechts: ["geraete", "fern", "timer", "ruhe", "schnellzugriff"], farbig: false, beschriftung: false, grund: true, arbeitsflaechenStil: "striche", uhrStil: "gross", datumFormat: "kurz" } }
    ]

    function wert(name) {
        return Einstellungen.wert("leiste." + name, vorgabe[name]);
    }
    function art(kennung) {
        return String(kennung).split(":")[0];
    }
    function teil(kennung) {
        return alle.find(t => t.id === art(kennung)) ?? null;
    }
    function quelle(kennung) {
        const t = teil(kennung);
        return t ? Qt.resolvedUrl("teile/Teil" + (t.datei ?? "Knopf") + ".qml") : "";
    }
    // Was wirklich gezeigt wird: ohne Unbekanntes und Doppeltes.
    function gueltig(liste) {
        return Array.from(liste ?? []).filter((k, i, l) => teil(k) && l.indexOf(k) === i);
    }
    function benutzt(t) {
        return seiten.some(s => wert(s[0]).some(k => art(k) === t.id));
    }
    // Freie Kennung für einen Baustein, der öfter vorkommen darf.
    function neueKennung(id) {
        const da = [].concat(...seiten.map(s => wert(s[0])));
        if (!teil(id)?.mehrfach || da.indexOf(id) < 0)
            return id;
        let n = 1;
        while (da.indexOf(id + ":" + n) >= 0)
            n++;
        return id + ":" + n;
    }
    function nimmVorlage(v) {
        for (const k in v.werte)
            Einstellungen.setze("leiste." + k, JSON.parse(JSON.stringify(v.werte[k]))); // eine Kopie, sonst teilen sich beide die Liste
    }
}
