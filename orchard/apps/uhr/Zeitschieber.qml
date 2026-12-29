import QtQuick
import qs.dienste
import qs.bausteine

// Schlanker Schieber für ±12 Stunden in Viertelstunden: Mitte = jetzt. Ziehen, Klicken, Mausrad, Pfeiltasten.
Item {
    id: wurzel

    property int minuten: 0 // −720 … 720
    signal bewegt(int neu)
    readonly property real _x: (minuten + 720) / 1440 * (width - 16) + 8

    implicitHeight: 30
    activeFocusOnTab: true
    Accessible.role: Accessible.Slider
    Accessible.name: Sprache.t("Zeitschieber", "Time slider")
    function _setze(m) {
        bewegt(Math.max(-720, Math.min(720, Math.round(m / 15) * 15)));
    }
    Keys.onLeftPressed: _setze(minuten - 15)
    Keys.onRightPressed: _setze(minuten + 15)
    Keys.onEscapePressed: _setze(0)

    Rectangle {
        // Spur
        x: 8
        width: parent.width - 16
        anchors.verticalCenter: parent.verticalCenter
        height: 4
        radius: 2
        color: Optik.linie
    }
    Rectangle {
        // Strecke von jetzt bis zur gewählten Zeit
        x: Math.min(wurzel._x, wurzel.width / 2)
        width: Math.abs(wurzel._x - wurzel.width / 2)
        anchors.verticalCenter: parent.verticalCenter
        height: 4
        color: Optik.akzent
    }
    // Striche alle drei Stunden, die Mitte (jetzt) höher
    Repeater {
        model: 9
        Rectangle {
            required property int index
            x: 8 + index / 8 * (wurzel.width - 16) - width / 2
            anchors.verticalCenter: parent.verticalCenter
            width: index === 4 ? 2 : 1
            height: index === 4 ? 16 : 9
            radius: 1
            color: index === 4 ? Optik.text : Optik.leise
            opacity: index === 4 ? 0.7 : 0.45
        }
    }
    Rectangle {
        x: wurzel._x - width / 2
        anchors.verticalCenter: parent.verticalCenter
        width: maus.pressed ? 20 : 16
        height: width
        radius: width / 2
        color: wurzel.minuten === 0 ? Optik.text : Optik.akzent
        border.width: 2
        border.color: Optik.dunkel ? "#1c1d21" : "#ffffff"
        Behavior on width {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
    }
    Fokusring {}
    MouseArea {
        id: maus
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        function nimm(x) {
            wurzel._setze((x - 8) / (wurzel.width - 16) * 1440 - 720);
        }
        onPressed: e => nimm(e.x)
        onPositionChanged: e => {
            if (pressed)
                nimm(e.x);
        }
        onDoubleClicked: wurzel._setze(0)
        onWheel: e => wurzel._setze(wurzel.minuten + (e.angleDelta.y > 0 ? 15 : -15))
    }
}
