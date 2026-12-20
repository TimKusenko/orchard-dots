import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine

// Kopfzeile, Kacheln, Mitteilungsverlauf – oder das Bearbeiten.
ColumnLayout {
    id: wurzel

    property bool bearbeiten: false
    signal seiteGewuenscht(string name)
    spacing: 14

    component Rund: Knopf {
        implicitWidth: 36
        implicitHeight: 36
        radius: 18
    }

    RowLayout {
        Layout.fillWidth: true
        spacing: 7
        Column {
            Layout.fillWidth: true
            Layout.leftMargin: 4
            SystemClock {
                id: uhr
                precision: SystemClock.Hours
                enabled: wurzel.visible
            }
            Schrift {
                width: parent.width
                text: wurzel.bearbeiten ? Sprache.t("Bearbeiten", "Edit") : uhr.date.toLocaleString(Sprache.gebiet, "dddd")
                groesse: Optik.gross + 7
                font.weight: Font.Bold
            }
            Schrift {
                width: parent.width
                leise: true
                groesse: Optik.klein
                text: wurzel.bearbeiten ? Sprache.t("Ziehen sortiert", "Drag to sort") : uhr.date.toLocaleString(Sprache.gebiet, "d. MMMM") + (Akku.da ? " · " + Akku.prozent + " %" : "")
            }
        }
        Rund {
            visible: !wurzel.bearbeiten
            symbol: "edit"
            Accessible.name: Sprache.t("Kacheln bearbeiten", "Edit tiles")
            onGedrueckt: wurzel.bearbeiten = true
        }
        Rund {
            visible: !wurzel.bearbeiten
            symbol: "settings"
            Accessible.name: Sprache.t("Einstellungen", "Settings")
            onGedrueckt: Flaechen.oeffne("einstellungen", "schnellzugriff")
        }
        Rund {
            visible: !wurzel.bearbeiten
            symbol: "lock"
            Accessible.name: Sprache.t("Sperren", "Lock")
            onGedrueckt: {
                Flaechen.schliesse();
                Energie.sperren();
            }
        }
        Rund {
            visible: !wurzel.bearbeiten
            symbol: "power_settings_new"
            Accessible.name: Sprache.t("Ausschalten", "Power")
            onGedrueckt: Flaechen.oeffne("ausschalten")
        }
        Rund {
            visible: wurzel.bearbeiten
            symbol: "restart_alt"
            Accessible.name: Sprache.t("Vorgabe wiederherstellen", "Restore default")
            onGedrueckt: Einstellungen.zuruecksetzen("schnellzugriff.kacheln")
        }
        Knopf {
            visible: wurzel.bearbeiten
            implicitHeight: 36
            radius: 18
            aktiv: true
            symbol: "check"
            text: Sprache.t("Fertig", "Done")
            onGedrueckt: wurzel.bearbeiten = false
        }
    }
    Kachelfeld {
        Layout.fillWidth: true
        bearbeiten: wurzel.bearbeiten
        onSeiteGewuenscht: name => wurzel.seiteGewuenscht(name)
    }
    Loader {
        Layout.fillWidth: true
        active: wurzel.bearbeiten
        visible: active
        sourceComponent: Vorrat {}
    }
    Verlauf {
        Layout.fillWidth: true
        visible: !wurzel.bearbeiten && Mitteilungen.verlauf.length > 0 && Einstellungen.wert("schnellzugriff.verlauf", true)
    }
}
