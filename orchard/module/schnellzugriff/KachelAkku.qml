import QtQuick
import qs.dienste
import qs.bausteine

Item {
    id: wurzel

    property string groesse: "breit"
    property bool beschriftet: true
    readonly property bool klein: groesse === "klein"
    readonly property color farbe: Akku.knapp ? Optik.warnung : Akku.laedt ? Optik.gut : Optik.akzent
    signal gedrueckt

    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: Sprache.t("Akku ", "Battery ") + Akku.prozent + " %"
    Keys.onReturnPressed: gedrueckt()
    Keys.onSpacePressed: gedrueckt()

    KachelGrund {
        anchors.fill: parent
        beruehrt: maus.containsMouse
        fokus: wurzel.activeFocus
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
        width: wurzel.klein ? Math.min(40, wurzel.width * 0.48) : Math.min(40, wurzel.height - 24)
        height: width
        dicke: 4
        x: wurzel.klein ? (wurzel.width - width) / 2 : 12
        y: wurzel.klein ? (wurzel.beschriftet ? (wurzel.height - height - 19) / 2 : (wurzel.height - height) / 2) : (wurzel.height - height) / 2
        wert: Akku.stand
        farbe: wurzel.farbe
        Schrift {
            visible: !bild.visible
            anchors.centerIn: parent
            text: Akku.prozent
            groesse: Optik.klein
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
        visible: wurzel.klein && wurzel.beschriftet
        anchors.top: ring.bottom
        anchors.topMargin: 5
        anchors.horizontalCenter: parent.horizontalCenter
        text: Sprache.t("Akku", "Battery")
        groesse: Optik.klein
        font.weight: Font.Medium
    }
}
