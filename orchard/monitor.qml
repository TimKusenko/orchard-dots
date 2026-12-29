//@ pragma UseQApplication
//@ pragma AppId orchard-monitor
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.monitor

// Monitor: Leistung, Speicher (wer belegt ihn), laufende Programme, Autostart, Fehler.
// Argument: speicher, programme, autostart oder fehler.
ShellRoot {
    AppFenster {
        id: fenster
        titel: Sprache.t("Monitor", "Monitor")
        seiten: [
            { id: "leistung", symbol: "monitoring", de: "Leistung", en: "Performance" },
            { id: "speicher", symbol: "memory", de: "Speicher", en: "Memory" },
            { id: "programme", symbol: "apps", de: "Programme", en: "Programs" },
            { id: "autostart", symbol: "rocket_launch", de: "Autostart", en: "Autostart" },
            { id: "fehler", symbol: "bug_report", de: "Fehler", en: "Errors" }
        ]
        einstellungsSeite: "system" // Takt und Speicher-Ziele stehen unter System → Leistung
        Component.onCompleted: if (["speicher", "programme", "autostart", "fehler"].indexOf(argument) >= 0)
            seite = argument
        onGerufen: arg => {
            if (["leistung", "speicher", "programme", "autostart", "fehler"].indexOf(arg) >= 0)
                seite = arg;
        }
        // Programme: Suche oben rechts in der Werkzeugleiste, wie in allen Programmen.
        suche: seite === "programme"
        suchHinweis: Sprache.t("Programm suchen", "Search programs")
        onSeiteChanged: suchText = ""
        Monitor {
            anchors.fill: parent
            filter: fenster.suchText
            seite: fenster.seite
            sichtbar: fenster.backingWindowVisible
            onZeige: s => fenster.seite = s
        }
    }
}
