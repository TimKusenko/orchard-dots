import QtQuick
import qs.dienste
import qs.bausteine

// Kleines Schild mit einem Zustand.
Rectangle {
    id: wurzel
    property string zustand: ""
    readonly property color ton: Geschaeft.farbe(zustand)
    implicitWidth: schrift.implicitWidth + 16
    implicitHeight: 22
    radius: 11
    color: Qt.rgba(ton.r, ton.g, ton.b, 0.16)
    Schrift {
        id: schrift
        anchors.centerIn: parent
        text: Geschaeft.name(wurzel.zustand)
        stufe: "klein"
        leise: false
        color: wurzel.zustand !== "" && wurzel.ton !== Optik.leise ? wurzel.ton : Optik.text
    }
}
