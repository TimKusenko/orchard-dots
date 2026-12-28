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
        // Aus: eine deutlich sichtbare, aber ruhige Spur – im Hellen etwas kräftiger, sonst verschwindet sie auf Weiß.
        color: wurzel.an ? (maus.containsMouse ? Qt.lighter(Optik.akzent, 1.06) : Optik.akzent) : Optik.dunkel ? Qt.rgba(1, 1, 1, maus.containsMouse ? 0.2 : 0.15) : Qt.rgba(0, 0, 0, maus.containsMouse ? 0.17 : 0.13)
        Behavior on color {
            ColorAnimation {
                duration: Bewegung.effekt
            }
        }
        Fokusring {
            an: wurzel.activeFocus
            rundung: parent.radius
        }
        // Weicher Schatten unter dem Knopf: ein Rechteck, kein Effekt – kostet nichts.
        Rectangle {
            x: knauf.x
            y: knauf.y + 1
            width: knauf.width
            height: knauf.height
            radius: knauf.radius
            color: Qt.rgba(0, 0, 0, Optik.dunkel ? 0.3 : 0.16)
        }
        Rectangle {
            id: knauf
            y: 3
            x: wurzel.an ? parent.width - width - 3 : 3
            width: maus.pressed && Bewegung.federn ? 23 : 19
            height: 19
            radius: 9.5
            color: "#ffffff"
            // Federn: der Knopf schnellt mit leichtem Überschwingen hinüber.
            Behavior on x {
                NumberAnimation {
                    duration: Bewegung.federn ? Bewegung.oeffnen * 0.7 : Bewegung.effekt
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Bewegung.federn ? Bewegung.federnd : Bewegung.weich
                }
            }
            Behavior on width {
                NumberAnimation {
                    duration: Bewegung.effekt
                }
            }
        }
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        onClicked: wurzel._um()
    }
}
