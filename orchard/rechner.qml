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
        // Klein und schwebend wie ein Taschenrechner; Wissenschaft, Programmierer und Einheiten brauchen mehr Breite.
        readonly property string modus: Einstellungen.wert("rechner.modus", "standard")
        implicitWidth: modus === "standard" ? 380 : modus === "einheiten" ? 760 : 720
        implicitHeight: modus === "programmierer" ? 640 : 600
        minimumSize: Qt.size(340, 500)
        werkzeugleiste: false // der Rechner hat oben seine eigene Umschaltleiste
        knoepfeMitte: 32 // auf der Höhe der Umschaltleiste
        einstellungsSeite: "programme"
        menues: [{ id: "darstellung", punkte: [
                    { id: "modus.standard", de: "Standard", en: "Basic", taste: "Strg+1", haken: modus === "standard" },
                    { id: "modus.wissenschaft", de: "Wissenschaftlich", en: "Scientific", taste: "Strg+2", haken: modus === "wissenschaft" },
                    { id: "modus.programmierer", de: "Programmierer", en: "Programmer", taste: "Strg+3", haken: modus === "programmierer" },
                    { id: "modus.einheiten", de: "Einheiten", en: "Units", taste: "Strg+4", haken: modus === "einheiten" },
                    { strich: true },
                    { id: "rechner.verlauf", de: "Verlauf", en: "History", taste: "Strg+H" }] },
            { id: "bearbeiten", punkte: [
                    { id: "rechner.kopieren", de: "Ergebnis kopieren", en: "Copy Result", taste: "Strg+C" },
                    { id: "rechner.rechnungKopieren", de: "Rechnung mit Ergebnis kopieren", en: "Copy Calculation", taste: "Strg+Umschalt+C" },
                    { id: "rechner.verlaufLeeren", de: "Verlauf leeren", en: "Clear History" }] },
            { id: "hilfe", punkte: [{ id: "rechner.tasten", de: "Tastenkürzel", en: "Keyboard Shortcuts", taste: "F1" }] }]
        onMenuePunkt: id => rechner.menue(id)
        Rechner {
            id: rechner
            anchors.fill: parent
            knoepfeFrei: fenster.knoepfeBreite
        }
    }
}
