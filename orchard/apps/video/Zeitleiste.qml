import QtQuick
import qs.dienste
import "zeit.js" as Zeit

// Zeitleiste des Spielers: dünn, beim Überfahren dicker, mit Zeit an der Maus. Ziehen spult live,
// ein Klick springt. Kapitel gibt es nicht; dafür zeigt sie, wie weit der Puffer bei Streams reicht.
Item {
    id: wurzel

    property real position: 0 // ms
    property real dauer: 0
    property real puffer: 0 // 0…1 ab der Position (nur Streams)
    readonly property bool zieht: maus.pressed
    readonly property bool ueber: maus.containsMouse || maus.pressed
    property real _hand: 0
    signal springe(real ms)

    implicitHeight: 22
    readonly property real anteil: dauer > 0 ? Math.max(0, Math.min(1, (zieht ? _hand : position) / dauer)) : 0

    Rectangle {
        id: bahn
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: wurzel.ueber ? 7 : 4
        radius: height / 2
        color: Qt.rgba(1, 1, 1, 0.25)
        Behavior on height {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        Rectangle {
            visible: wurzel.puffer > 0
            x: parent.width * wurzel.anteil
            width: Math.min(parent.width - x, parent.width * wurzel.puffer * (1 - wurzel.anteil))
            height: parent.height
            radius: parent.radius
            color: Qt.rgba(1, 1, 1, 0.22)
        }
        // Wo die Maus steht: ein heller Schimmer bis dorthin
        Rectangle {
            visible: maus.containsMouse && !wurzel.zieht
            width: Math.max(0, Math.min(parent.width, maus.mouseX))
            height: parent.height
            radius: parent.radius
            color: Qt.rgba(1, 1, 1, 0.18)
        }
        Rectangle {
            width: parent.width * wurzel.anteil
            height: parent.height
            radius: parent.radius
            color: Optik.akzent
        }
    }
    Rectangle {
        x: bahn.width * wurzel.anteil - width / 2
        anchors.verticalCenter: parent.verticalCenter
        width: wurzel.ueber ? 15 : 0
        height: width
        radius: width / 2
        color: "#ffffff"
        Behavior on width {
            NumberAnimation {
                duration: Bewegung.effekt
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.federnd
            }
        }
    }
    // Zeit an der Maus
    Rectangle {
        visible: maus.containsMouse && wurzel.dauer > 0
        y: -height - 8
        x: Math.max(0, Math.min(wurzel.width - width, (wurzel.zieht ? bahn.width * wurzel.anteil : maus.mouseX) - width / 2))
        width: zeitText.implicitWidth + 16
        height: 26
        radius: 8
        color: Qt.rgba(0, 0, 0, 0.75)
        Text {
            id: zeitText
            anchors.centerIn: parent
            color: "#ffffff"
            font.family: Optik.schrift
            font.pixelSize: Optik.klein
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
            text: Zeit.dauer(wurzel.zieht ? wurzel._hand : Math.max(0, Math.min(1, maus.mouseX / Math.max(1, wurzel.width))) * wurzel.dauer)
        }
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        anchors.topMargin: -6
        anchors.bottomMargin: -6
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        enabled: wurzel.dauer > 0
        function ms(x) {
            return Math.max(0, Math.min(1, x / Math.max(1, width))) * wurzel.dauer;
        }
        onPressed: e => {
            wurzel._hand = ms(e.x);
            wurzel.springe(wurzel._hand);
        }
        onPositionChanged: e => {
            if (pressed) {
                wurzel._hand = ms(e.x);
                ziehTakt.start();
            }
        }
        onReleased: wurzel.springe(wurzel._hand)
    }
    // Beim Ziehen nicht jede Mausbewegung spulen: alle 120 ms reicht und schont den Rechner.
    Timer {
        id: ziehTakt
        interval: 120
        onTriggered: wurzel.springe(wurzel._hand)
    }
}
