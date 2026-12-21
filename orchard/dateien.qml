//@ pragma UseQApplication
//@ pragma AppId orchard-dateien
//@ pragma IconTheme Papirus-Dark
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.dateien

// Dateien: der eigene Dateimanager. Argument: ein Ordner oder eine Datei, die dann markiert ist.
ShellRoot {
    AppFenster {
        id: fenster
        titel: Sprache.t("Dateien", "Files")
        // Dateien bringt Seitenleiste (Orte) und Werkzeugleiste (Pfad, Suche oben rechts) selbst mit,
        // in denselben Maßen wie der gemeinsame Rahmen.
        werkzeugleiste: false
        onGerufen: arg => {
            if (arg !== "")
                dateien.oeffneOrt(arg);
        }
        Dateien {
            id: dateien
            anchors.fill: parent
            sichtbar: fenster.backingWindowVisible
            argument: fenster.argument
        }
    }
}
