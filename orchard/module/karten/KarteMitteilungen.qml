import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.module.schnellzugriff

// Die letzten drei Mitteilungen.
Item {
    id: wurzel

    readonly property var liste: Mitteilungen.verlauf.slice(0, 3)
    implicitHeight: spalte.implicitHeight + 28
    Column {
        id: spalte
        x: 14
        y: 14
        width: parent.width - 28
        spacing: 8
        Kartenkopf {
            width: parent.width
            symbol: Mitteilungen.ruhe ? "notifications_paused" : "notifications"
            an: Mitteilungen.verlauf.length > 0
            text: Sprache.t("Mitteilungen", "Notifications")
            zeile: Mitteilungen.verlauf.length === 0 ? Sprache.t("Nichts Neues", "Nothing new") : Mitteilungen.verlauf.length + Sprache.t(" im Verlauf", " in history")
            onGewaehlt: Flaechen.oeffne("schnellzugriff", "mitteilungen")
            Knopf {
                visible: Mitteilungen.verlauf.length > 0
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 34
                height: 34
                radius: 17
                flach: true
                symbol: "clear_all"
                symbolGroesse: 20
                Accessible.name: Sprache.t("Alle löschen", "Clear all")
                onGedrueckt: Mitteilungen.raeumeAuf()
            }
        }
        Repeater {
            model: ScriptModel {
                values: wurzel.liste
            }
            Item {
                id: zeile
                required property var modelData
                width: spalte.width
                height: 36
                Rectangle {
                    anchors.fill: parent
                    anchors.leftMargin: -6
                    anchors.rightMargin: -6
                    radius: 12
                    color: maus.containsMouse ? Optik.beruehrt : "transparent"
                }
                Rectangle {
                    x: 1
                    y: 5
                    width: 3
                    height: parent.height - 10
                    radius: 1.5
                    color: Optik.akzent
                }
                Column {
                    x: 13
                    width: parent.width - 13
                    anchors.verticalCenter: parent.verticalCenter
                    Schrift {
                        width: parent.width
                        text: zeile.modelData.summary || zeile.modelData.appName
                        font.weight: Font.DemiBold
                    }
                    Schrift {
                        width: parent.width
                        visible: text !== ""
                        text: zeile.modelData.body.replace(/\s+/g, " ")
                        leise: true
                        groesse: Optik.klein
                    }
                }
                MouseArea {
                    id: maus
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: Flaechen.oeffne("schnellzugriff", "mitteilungen")
                }
            }
        }
    }
}
