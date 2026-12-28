import QtQuick
import qs.dienste

// Fokusring für alle Bedienelemente: zeigt, wo die Tastatur gerade steht – ein Ring in der Akzentfarbe
// mit etwas Abstand um das Element, damit er Inhalt und Form nicht überdeckt. Nur bei Tastaturfokus
// (Tab, Pfeile), nicht nach einem Mausklick. Blendet weich ein; kostet ruhend nichts (unsichtbar).
// Benutzung: als Kind des Elements, `rundung` = Rundung des Elements.
Rectangle {
    property bool an: parent?.activeFocus ?? false
    property real rundung: 8
    property real abstand: 3

    anchors.fill: parent
    anchors.margins: -abstand
    radius: rundung + abstand
    color: "transparent"
    border.width: 2
    border.color: Qt.alpha(Optik.akzent, Optik.dunkel ? 0.9 : 0.8)
    opacity: an ? 1 : 0
    visible: opacity > 0
    Behavior on opacity {
        NumberAnimation {
            duration: Bewegung.effekt * 0.7
        }
    }
    Accessible.ignored: true
}
