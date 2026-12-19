import QtQuick
import qs.dienste

Item {
    id: wurzel

    property bool an: false
    property string name: ""
    signal umgeschaltet(bool neu)

    function _um() {
        Klang.spiele(an ? "aus" : "an");
        umgeschaltet(!an);
    }

    implicitWidth: 42
    implicitHeight: 25
    activeFocusOnTab: true
    opacity: enabled ? 1 : 0.45
    Accessible.role: Accessible.CheckBox
    Accessible.name: name
    Accessible.checked: an
    Accessible.onToggleAction: wurzel._um()
    Keys.onSpacePressed: wurzel._um()
    Keys.onReturnPressed: wurzel._um()

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: wurzel.an ? Optik.akzent : Optik.beruehrt
        border.width: wurzel.activeFocus ? 2 : 0
        border.color: Optik.text
        Behavior on color {
            ColorAnimation {
                duration: Bewegung.effekt
            }
        }
        Rectangle {
            y: 3
            x: wurzel.an ? parent.width - width - 3 : 3
            width: maus.pressed ? 23 : 19
            height: 19
            radius: 9.5
            color: "#ffffff"
            Behavior on x {
                NumberAnimation {
                    duration: Bewegung.effekt
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Bewegung.weich
                }
            }
        }
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        onClicked: wurzel._um()
    }
}
