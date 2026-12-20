import QtQuick
import qs.dienste
import qs.bausteine

// Ein Programm im Gitter: Symbol, darunter der Name.
Item {
    id: kachel

    required property var programm
    property int symbol: 56
    property bool an: false // mit der Tastatur ausgewählt
    signal gewaehlt
    signal menueGewuenscht(real x, real y)

    Accessible.role: Accessible.Button
    Accessible.name: programm.name
    Accessible.onPressAction: kachel.gewaehlt()

    Rectangle {
        anchors.fill: parent
        anchors.margins: 4
        radius: Optik.kartenRundung
        color: kachel.an ? Qt.alpha(Optik.akzent, 0.26) : Optik.beruehrt
        border.width: 1
        border.color: kachel.an ? Qt.alpha(Optik.akzent, 0.55) : Optik.kartenLinie
        opacity: kachel.an || maus.containsMouse ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
    }
    Column {
        anchors.centerIn: parent
        width: parent.width - 16
        spacing: 8
        Image {
            id: bild
            anchors.horizontalCenter: parent.horizontalCenter
            width: kachel.symbol
            height: width
            source: Programme.symbol(kachel.programm)
            sourceSize: Qt.size(Math.ceil(width * 1.08 * Screen.devicePixelRatio), Math.ceil(height * 1.08 * Screen.devicePixelRatio))
            asynchronous: true
            smooth: true
            scale: maus.pressed ? 0.9 : maus.containsMouse || kachel.an ? 1.08 : 1
            Behavior on scale {
                NumberAnimation {
                    duration: Bewegung.oeffnen * 0.6
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Bewegung.federnd
                }
            }
        }
        Schrift {
            width: parent.width
            horizontalAlignment: Text.AlignHCenter
            groesse: Optik.klein + 1
            font.weight: kachel.an ? Font.DemiBold : Font.Normal
            text: kachel.programm.name
        }
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: e => {
            if (e.button === Qt.RightButton) {
                kachel.menueGewuenscht(e.x, e.y);
                return;
            }
            Klang.spiele("klick");
            kachel.gewaehlt();
        }
    }
}
