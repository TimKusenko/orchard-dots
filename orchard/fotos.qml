//@ pragma UseQApplication
//@ pragma AppId orchard-fotos
//@ pragma IconTheme Papirus-Dark
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.fotos

// Fotos. Argument: ein Bild (Doppelklick in Dateien) oder ein Ordner.
ShellRoot {
    AppFenster {
        id: fenster
        titel: Sprache.t("Fotos", "Photos")
        implicitWidth: 1100
        implicitHeight: 720
        property string offen: argument
        onGerufen: arg => {
            if (arg !== "")
                offen = arg;
        }
        Fotos {
            anchors.fill: parent
            argument: fenster.offen
        }
    }
}
