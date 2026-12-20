import QtQuick
import qs.dienste
import qs.bausteine

// Drei Punkte, solange auf eine Antwort gewartet wird.
Row {
    id: wurzel

    property string text: ""
    property real takt: 0
    spacing: 6
    NumberAnimation on takt {
        running: wurzel.visible && Bewegung.an && Flaechen.offen === "assistent" && !Flaechen.gesperrt
        loops: Animation.Infinite
        from: 0
        to: 3
        duration: 1100
    }
    Row {
        anchors.verticalCenter: parent.verticalCenter
        spacing: 5
        Repeater {
            model: 3
            Rectangle {
                required property int index
                width: 7
                height: 7
                radius: 4
                color: Optik.akzent
                opacity: !Bewegung.an || Math.floor(wurzel.takt) === index ? 1 : 0.35
            }
        }
    }
    Schrift {
        anchors.verticalCenter: parent.verticalCenter
        visible: text !== ""
        leftPadding: 4
        text: wurzel.text
        leise: true
        groesse: Optik.klein + 1
    }
}
