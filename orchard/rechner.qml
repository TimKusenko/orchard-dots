//@ pragma UseQApplication
//@ pragma AppId orchard-rechner
//@ pragma IconTheme Papirus-Dark
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.rechner

// Rechner: Standard, wissenschaftlich, Einheiten.
ShellRoot {
    AppFenster {
        id: fenster
        titel: Sprache.t("Rechner", "Calculator")
        // Klein und schwebend wie ein Taschenrechner; Wissenschaft und Einheiten brauchen mehr Breite.
        readonly property string modus: Einstellungen.wert("rechner.modus", "standard")
        implicitWidth: modus === "wissenschaft" ? 660 : modus === "einheiten" ? 760 : 360
        implicitHeight: modus === "einheiten" ? 600 : 560
        minimumSize: Qt.size(320, 480)
        werkzeugleiste: false // der Rechner hat oben seine eigene Umschaltleiste
        Rechner {
            anchors.fill: parent
        }
    }
}
