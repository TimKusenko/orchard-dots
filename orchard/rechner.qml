//@ pragma UseQApplication
//@ pragma AppId orchard-rechner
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
        knoepfeMitte: 32 // auf der Höhe der Umschaltleiste
        menues: [{ id: "darstellung", punkte: [
                    { id: "modus.standard", de: "Standard", en: "Basic", taste: "Strg+1", haken: modus === "standard" },
                    { id: "modus.wissenschaft", de: "Wissenschaftlich", en: "Scientific", taste: "Strg+2", haken: modus === "wissenschaft" },
                    { id: "modus.einheiten", de: "Einheiten", en: "Units", taste: "Strg+3", haken: modus === "einheiten" }] }]
        onMenuePunkt: id => {
            if (id.startsWith("modus."))
                Einstellungen.setze("rechner.modus", id.slice(6));
        }
        Rechner {
            anchors.fill: parent
        }
    }
}
