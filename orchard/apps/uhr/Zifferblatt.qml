import QtQuick
import qs.dienste

// Kleines Zifferblatt für eine Zeile der Weltzeit: hell bei Tag, dunkel bei Nacht.
// Nur Rechtecke (kein Canvas, kein Schatten) – billig genug für jede Listenzeile.
Rectangle {
    id: wurzel

    property int stunde: 0
    property int minute: 0
    property bool tag: true
    readonly property color zeiger: tag ? "#1b1c20" : "#f2f2f5"

    implicitWidth: 52
    implicitHeight: 52
    radius: width / 2
    color: tag ? "#f4f4f6" : "#26272d"
    border.width: 1
    border.color: tag ? Qt.rgba(0, 0, 0, 0.12) : Qt.rgba(1, 1, 1, 0.14)
    Accessible.ignored: true
    // Vier Striche für 12, 3, 6 und 9 Uhr
    Repeater {
        model: 4
        Rectangle {
            required property int index
            x: wurzel.width / 2 - width / 2
            y: 3
            width: 1.5
            height: 4
            color: wurzel.zeiger
            opacity: 0.45
            transform: Rotation {
                origin.x: 0.75
                origin.y: wurzel.height / 2 - 3
                angle: index * 90
            }
        }
    }
    Rectangle {
        // Stundenzeiger
        x: wurzel.width / 2 - width / 2
        y: wurzel.height / 2 - height + 2
        width: 3
        height: wurzel.height * 0.27
        radius: 1.5
        color: wurzel.zeiger
        transform: Rotation {
            origin.x: 1.5
            origin.y: wurzel.height * 0.27 - 2
            angle: (wurzel.stunde % 12 + wurzel.minute / 60) * 30
        }
    }
    Rectangle {
        // Minutenzeiger
        x: wurzel.width / 2 - width / 2
        y: wurzel.height / 2 - height + 2
        width: 2
        height: wurzel.height * 0.4
        radius: 1
        color: wurzel.zeiger
        transform: Rotation {
            origin.x: 1
            origin.y: wurzel.height * 0.4 - 2
            angle: wurzel.minute * 6
        }
    }
    Rectangle {
        anchors.centerIn: parent
        width: 5
        height: 5
        radius: 2.5
        color: Optik.akzent
    }
}
