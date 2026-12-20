import QtQuick
import qs.dienste
import qs.bausteine

Item {
    id: wurzel

    property string groesse: "breit"
    property bool beschriftet: true
    readonly property bool klein: groesse === "klein"
    readonly property bool gross: groesse === "gross"
    readonly property color farbe: Akku.knapp ? Optik.warnung : Akku.laedt ? Optik.gut : Optik.akzent
    signal gedrueckt

    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: Sprache.t("Akku ", "Battery ") + Akku.prozent + " %"
    Keys.onReturnPressed: gedrueckt()
    Keys.onSpacePressed: gedrueckt()

    Karte {
        anchors.fill: parent
        visible: !wurzel.klein
        radius: wurzel.gross ? Optik.rundung : Math.min(height / 2, Optik.rundung)
        beruehrt: maus.containsMouse
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        onClicked: {
            Klang.spiele("klick");
            wurzel.gedrueckt();
        }
    }
    Ring {
        id: ring
        width: wurzel.klein ? Math.min(wurzel.width, wurzel.height - (wurzel.beschriftet ? 21 : 0)) : wurzel.gross ? Math.min(wurzel.width, wurzel.height) - 66 : Math.min(46, wurzel.height - 24)
        height: width
        dicke: wurzel.gross ? 10 : 5
        x: wurzel.klein || wurzel.gross ? (wurzel.width - width) / 2 : 12
        y: wurzel.klein ? (wurzel.beschriftet ? 0 : (wurzel.height - height) / 2) : wurzel.gross ? 16 : (wurzel.height - height) / 2
        wert: Akku.stand
        farbe: wurzel.farbe
        Schrift {
            visible: !bild.visible
            anchors.centerIn: parent
            text: Akku.prozent + (wurzel.gross ? " %" : "")
            groesse: wurzel.gross ? 24 : Optik.gross + 2
            font.weight: Font.Bold
        }
        Symbol {
            id: bild
            visible: wurzel.groesse === "breit"
            anchors.centerIn: parent
            name: Akku.laedt ? "bolt" : "battery_full"
            groesse: 18
            voll: true
        }
    }
    Column {
        visible: wurzel.groesse === "breit"
        anchors {
            left: ring.right
            right: parent.right
            leftMargin: 10
            rightMargin: 12
            verticalCenter: parent.verticalCenter
        }
        spacing: 1
        Schrift {
            text: Akku.prozent + " %"
            font.weight: Font.DemiBold
        }
        Schrift {
            width: parent.width
            text: Akku.zustand
            leise: true
            groesse: Optik.klein
        }
    }
    Schrift {
        visible: wurzel.gross || wurzel.klein && wurzel.beschriftet
        anchors.bottom: parent.bottom
        anchors.bottomMargin: wurzel.gross ? 14 : 0
        anchors.horizontalCenter: parent.horizontalCenter
        text: wurzel.gross ? Akku.zustand : Sprache.t("Akku", "Battery")
        leise: true
        groesse: Optik.klein
    }
}
