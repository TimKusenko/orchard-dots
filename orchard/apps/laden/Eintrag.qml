import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Eine Zeile: Symbol, Name, Beschreibung, Quelle, installiert-Zeichen.
Rectangle {
    id: wurzel

    required property var e
    property bool gewaehlt: false
    signal oeffne

    height: 62
    radius: Optik.rundung * 0.8
    color: maus.containsMouse || gewaehlt ? Optik.erhoben : "transparent"
    Image {
        id: bild
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 36
        height: 36
        sourceSize: Qt.size(72, 72)
        source: Quickshell.iconPath(wurzel.e.id ?? wurzel.e.paket, true) || Quickshell.iconPath(wurzel.e.paket, true)
        visible: status === Image.Ready
    }
    Rectangle {
        visible: !bild.visible
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 36
        height: 36
        radius: 11
        color: Qt.rgba(Optik.akzent.r, Optik.akzent.g, Optik.akzent.b, 0.2)
        Symbol {
            anchors.centerIn: parent
            name: wurzel.e.quelle === "flatpak" ? "deployed_code" : "package_2"
            color: Optik.akzent
        }
    }
    Column {
        x: 60
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width - x - rechts.width - 20
        spacing: 2
        Schrift {
            width: parent.width
            text: wurzel.e.name
            font.weight: Font.DemiBold
        }
        Schrift {
            width: parent.width
            text: wurzel.e.text || wurzel.e.paket
            groesse: Optik.klein
            leise: true
        }
    }
    Row {
        id: rechts
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 8
        Rectangle {
            visible: wurzel.e.quelle !== "repo"
            anchors.verticalCenter: parent.verticalCenter
            width: quelle.implicitWidth + 16
            height: 22
            radius: 11
            color: wurzel.e.quelle === "aur" ? Qt.rgba(0.9, 0.55, 0.2, 0.22) : Optik.erhoben
            Schrift {
                id: quelle
                anchors.centerIn: parent
                text: wurzel.e.quelle === "aur" ? "AUR" : "Flatpak"
                groesse: Optik.klein - 1
                font.weight: Font.DemiBold
            }
        }
        Symbol {
            visible: wurzel.e.da === true
            anchors.verticalCenter: parent.verticalCenter
            name: "check_circle"
            color: Optik.akzent
            groesse: 20
        }
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: wurzel.oeffne()
    }
}
