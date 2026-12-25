import QtQuick
import qs.dienste
import qs.bausteine

// Drei ruhig pulsierende Punkte mit Text: „sucht gerade“. Läuft nur, solange sichtbar.
Row {
    id: wurzel

    property string text: ""
    spacing: 10

    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 5
        Repeater {
            model: 3
            Rectangle {
                required property int index
                width: 7
                height: 7
                radius: 3.5
                color: Optik.akzent
                opacity: 0.25
                SequentialAnimation on opacity {
                    running: wurzel.visible && Bewegung.an
                    loops: Animation.Infinite
                    PauseAnimation {
                        duration: index * 160
                    }
                    NumberAnimation {
                        to: 1
                        duration: 320
                        easing.type: Easing.OutQuad
                    }
                    NumberAnimation {
                        to: 0.25
                        duration: 480
                        easing.type: Easing.InQuad
                    }
                    PauseAnimation {
                        duration: (2 - index) * 160
                    }
                }
            }
        }
    }
    Schrift {
        anchors.verticalCenter: parent.verticalCenter
        text: wurzel.text
        leise: true
    }
}
