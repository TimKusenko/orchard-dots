pragma Singleton

import QtQuick
import Quickshell

// Dauer und Kurven für alle Animationen.
// optik.animation: aus (sofort), dezent (kurz, ohne Nachfedern), normal, verspielt (etwas länger, federt nach).
// bewegung.tempo verfeinert das: 1 = wie der Stil, 2 = doppelt so schnell, 0 = aus.
Singleton {
    readonly property var stile: ["aus", "dezent", "normal", "verspielt"]
    readonly property string stil: {
        const s = Einstellungen.wert("optik.animation", "normal");
        return stile.indexOf(s) >= 0 ? s : "normal";
    }
    readonly property bool dezent: stil === "dezent"
    readonly property bool verspielt: stil === "verspielt"
    readonly property real tempo: Math.max(0, Einstellungen.wert("bewegung.tempo", 1)) * (stil === "aus" ? 0 : dezent ? 1.5 : verspielt ? 0.88 : 1)
    readonly property bool an: tempo > 0
    readonly property int oeffnen: an ? Math.round(420 / tempo) : 0
    readonly property int schliessen: an ? Math.round(170 / tempo) : 0
    readonly property int effekt: an ? Math.round(180 / tempo) : 0
    readonly property int versatz: an ? Math.round((dezent ? 16 : 28) / tempo) : 0
    // Beim Öffnen: dezent ohne, normal mit leichtem, verspielt mit deutlichem Überschwingen.
    readonly property var federnd: dezent ? [0.22, 0.9, 0.3, 1, 1, 1] : verspielt ? [0.3, 1.55, 0.42, 1, 1, 1] : [0.34, 1.28, 0.36, 1, 1, 1]
    readonly property var ruhig: [0.3, 0, 0.8, 0.15, 1, 1]
    // Verspielt federt auch das Weiche kaum merklich nach.
    readonly property var weich: verspielt ? [0.2, 0.9, 0.25, 1.06, 1, 1] : [0.2, 0.8, 0.2, 1, 1, 1]

    // Jede Art einzeln abschaltbar (Einstellungen → Bewegung). Aus heißt: diese Stelle erscheint sofort,
    // alles andere bewegt sich weiter. Mit „Animationen: Aus" ist alles aus.
    function teil(name) {
        return an && Einstellungen.wert("bewegung." + name, true) !== false;
    }
    readonly property bool fenster: teil("fenster") // Fenster öffnen und schließen (Hyprland)
    readonly property bool arbeitsflaechen: teil("arbeitsflaechen") // Wechsel der Arbeitsfläche (Hyprland)
    readonly property bool flaechen: teil("flaechen") // Suche, Schnellzugriff, Übersicht … klappen auf
    readonly property bool mitteilungen: teil("mitteilungen") // Mitteilungen fliegen ein
    readonly property bool start: teil("start") // Schreibtisch blendet beim Anmelden ein
    readonly property bool federn: teil("federn") // Knöpfe und Schalter federn unter der Maus
    // Wie Fenster erscheinen und Arbeitsflächen wechseln; unbekannte Werte fallen auf die Vorgabe.
    readonly property var fensterArten: ["wachsen", "gleiten", "aufklappen"]
    readonly property string fensterArt: _art("fensterArt", fensterArten)
    readonly property var flaechenArten: ["schieben", "senkrecht", "blenden"]
    readonly property string flaechenArt: _art("arbeitsflaechenArt", flaechenArten)
    function _art(name, liste) {
        const w = Einstellungen.wert("bewegung." + name, liste[0]);
        return liste.indexOf(w) >= 0 ? w : liste[0];
    }
}
