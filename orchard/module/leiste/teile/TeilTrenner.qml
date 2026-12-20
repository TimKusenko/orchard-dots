import QtQuick
import qs.dienste

Baustein {
    klickbar: false
    mitGrund: false
    wunsch: 9
    mindest: 0
    Rectangle {
        anchors.centerIn: parent
        width: 1.5
        height: Math.round(parent.height * 0.42)
        radius: 1
        color: leiste.leise
        opacity: 0.6
    }
}
