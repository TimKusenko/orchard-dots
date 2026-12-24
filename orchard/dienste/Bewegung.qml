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
}
