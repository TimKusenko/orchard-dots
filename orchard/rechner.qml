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
        implicitWidth: 820
        implicitHeight: 600
        minimumSize: Qt.size(380, 520)
        werkzeugleiste: false // der Rechner hat oben seine eigene Umschaltleiste
        Rechner {
            anchors.fill: parent
        }
    }
}
