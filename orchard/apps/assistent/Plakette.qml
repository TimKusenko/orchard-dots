import QtQuick
import qs.dienste
import qs.bausteine

// Zeigt, ob eine Antwort das Gerät bzw. das eigene Netz verlässt. Ruhig in beiden Fällen: Cloud ist kein Fehler.
Rectangle {
    property bool lokal: false
    readonly property color farbe: lokal ? Optik.gut : Optik.leise
    implicitWidth: zeile.implicitWidth + 14
    implicitHeight: 20
    radius: 10
    color: lokal ? Qt.alpha(farbe, 0.16) : Qt.alpha(Optik.text, 0.08)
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
