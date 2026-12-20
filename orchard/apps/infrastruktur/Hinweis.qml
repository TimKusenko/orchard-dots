import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Erklärung oder Warnung in einem Kasten.
Rectangle {
    id: wurzel
    property alias text: schrift.text
    property bool warnt: false
    Layout.fillWidth: true
    implicitHeight: schrift.implicitHeight + 24
    radius: Math.max(6, Optik.rundung - 6)
    color: "transparent"
    border.width: 1
    border.color: warnt ? Optik.warnung : Optik.linie
    Symbol {
        x: 13
        y: 11
        name: wurzel.warnt ? "warning" : "info"
        color: wurzel.warnt ? Optik.warnung : Optik.leise
    }
    Schrift {
        id: schrift
        anchors {
            left: parent.left
            right: parent.right
            leftMargin: 42
            rightMargin: 14
            verticalCenter: parent.verticalCenter
        }
        wrapMode: Text.Wrap
        elide: Text.ElideNone
        color: wurzel.warnt ? Optik.text : Optik.leise
    }
}
