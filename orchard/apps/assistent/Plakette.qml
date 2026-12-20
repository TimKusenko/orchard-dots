import QtQuick
import qs.dienste
import qs.bausteine

// Zeigt, ob eine Antwort das Gerät bzw. das eigene Netz verlässt.
Rectangle {
    property bool lokal: false
    readonly property color farbe: lokal ? Optik.gut : Optik.warnung
    implicitWidth: zeile.implicitWidth + 14
    implicitHeight: 20
    radius: 10
    color: Qt.alpha(farbe, 0.16)
    Row {
        id: zeile
        anchors.centerIn: parent
        spacing: 4
        Symbol {
            anchors.verticalCenter: parent.verticalCenter
            name: parent.parent.lokal ? "home" : "cloud"
            groesse: 13
            voll: true
            color: parent.parent.farbe
        }
        Schrift {
            anchors.verticalCenter: parent.verticalCenter
            text: parent.parent.lokal ? Sprache.t("Lokal", "Local") : "Cloud"
            groesse: Optik.klein
            color: parent.parent.farbe
        }
    }
}
