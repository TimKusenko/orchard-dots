import QtQuick
import qs.dienste
import qs.bausteine

// Regler von −100 bis +100 mit Mittelmarke: Titel links, Zahl rechts, darunter eine schlanke Spur,
// die von der Mitte aus füllt. Doppelklick setzt auf 0 zurück, Rad und Pfeiltasten gehen in Fünferschritten.
Item {
    id: wurzel

    property string titel: ""
    property real wert: 0 // −1 … 1
    signal bewegt(real neu)

    implicitWidth: 240
    implicitHeight: 46
    activeFocusOnTab: true
    Accessible.role: Accessible.Slider
    Accessible.name: titel
    Accessible.description: zahl.text

    function setze(v) {
        const n = Math.max(-1, Math.min(1, Math.round(v * 100) / 100));
        // Nahe der Mitte rastet der Regler ein.
        bewegt(Math.abs(n) < 0.03 ? 0 : n);
    }
    Keys.onLeftPressed: setze(wert - 0.05)
    Keys.onRightPressed: setze(wert + 0.05)

    Schrift {
        text: wurzel.titel
        groesse: Optik.klein + 1
        font.weight: Font.DemiBold
    }
    Schrift {
        id: zahl
        anchors.right: parent.right
        text: wurzel.wert === 0 ? "0" : (wurzel.wert > 0 ? "+" : "−") + Math.round(Math.abs(wurzel.wert) * 100)
        groesse: Optik.klein + 1
        color: wurzel.wert === 0 ? Optik.leise : Optik.akzent
        font.features: ({ tnum: 1 })
    }
    Item {
        id: spur
        anchors.bottom: parent.bottom
        width: parent.width
        height: 20
        readonly property real mitte: width / 2
        readonly property real ort: mitte + wurzel.wert * (width / 2 - knauf.width / 2)
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 4
            radius: 2
            color: Optik.beruehrt
        }
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            x: Math.min(spur.mitte, spur.ort)
            width: Math.abs(spur.ort - spur.mitte)
            height: 4
            radius: 2
            color: Optik.akzent
        }
        // Mittelmarke
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            x: spur.mitte - 1
            width: 2
            height: 12
            radius: 1
            color: Optik.leise
        }
        Rectangle {
            id: knauf
            anchors.verticalCenter: parent.verticalCenter
            x: spur.ort - width / 2
            width: 16
            height: 16
            radius: 8
            color: Optik.text
            border.width: wurzel.activeFocus ? 2 : 0
            border.color: Optik.akzent
        }
        MouseArea {
            anchors.fill: parent
            anchors.margins: -6
            cursorShape: Qt.PointingHandCursor
            function nimm(x) {
                wurzel.setze((x - 6 - spur.mitte) / (spur.width / 2 - knauf.width / 2));
            }
            onPressed: e => nimm(e.x)
            onPositionChanged: e => {
                if (pressed)
                    nimm(e.x);
            }
            onDoubleClicked: wurzel.bewegt(0)
            onWheel: e => wurzel.setze(wurzel.wert + (e.angleDelta.y > 0 ? 0.05 : -0.05))
        }
    }
}
