import QtQuick
import qs.dienste

// Schieberegler für die Einstellungen: dünne Spur, runder Griff mit Schatten.
// wert 0…1; Ziehen, Klicken, Pfeiltasten. Das Mausrad bleibt für die Seite.
Item {
    id: wurzel

    property real wert: 0
    property real schritt: 0.05
    property string name: ""
    readonly property bool zieht: maus.pressed
    property real _hand: 0
    readonly property real sichtbar: Math.max(0, Math.min(1, zieht ? _hand : wert))
    readonly property real griff: 20
    signal bewegt(real neu)

    implicitWidth: 230
    implicitHeight: 28
    activeFocusOnTab: true
    Accessible.role: Accessible.Slider
    Accessible.name: name

    function _setze(v) {
        _hand = Math.max(0, Math.min(1, v));
        bewegt(_hand);
    }
    Keys.onLeftPressed: _setze(wert - schritt)
    Keys.onRightPressed: _setze(wert + schritt)

    readonly property real _x: griff / 2 + (width - griff) * sichtbar
    Rectangle {
        id: spur
        x: wurzel.griff / 2
        width: parent.width - wurzel.griff
        anchors.verticalCenter: parent.verticalCenter
        height: 4
        radius: 2
        color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.12)
        Rectangle {
            width: wurzel._x - spur.x
            height: parent.height
            radius: 2
            color: Optik.akzent
        }
    }
    // Weicher Schatten aus zwei Lagen, ohne Effekt-Shader.
    Rectangle {
        x: wurzel._x - width / 2
        y: (parent.height - height) / 2 + 1.5
        width: wurzel.griff + 4
        height: width
        radius: width / 2
        color: Qt.rgba(0, 0, 0, Optik.dunkel ? 0.32 : 0.14)
    }
    Rectangle {
        x: wurzel._x - width / 2
        anchors.verticalCenter: parent.verticalCenter
        width: wurzel.griff
        height: width
        radius: width / 2
        color: Optik.dunkel ? "#ececf0" : "#ffffff"
        border.width: wurzel.activeFocus ? 2 : Optik.dunkel ? 0 : 1
        border.color: wurzel.activeFocus ? Optik.akzent : Qt.rgba(0, 0, 0, 0.1)
        scale: wurzel.zieht ? 1.12 : 1
        Behavior on scale {
            NumberAnimation {
                duration: Bewegung.effekt
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.federnd
            }
        }
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        anchors.topMargin: -4
        anchors.bottomMargin: -4
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        function ort(x) {
            return (x - wurzel.griff / 2) / Math.max(1, width - wurzel.griff);
        }
        onPressed: e => {
            wurzel.forceActiveFocus();
            wurzel._setze(ort(e.x));
        }
        onPositionChanged: e => wurzel._setze(ort(e.x))
        onReleased: Klang.spiele("regler")
        onWheel: e => e.accepted = false
    }
}
