import QtQuick
import qs.dienste
import "Zeit.js" as Zeit

// Runder Absenderkreis mit Initialen in einer Farbe aus der Adresse.
Rectangle {
    property string name: ""
    property string adresse: ""
    width: 36
    height: width
    radius: width / 2
    color: Zeit.farbe(adresse || name)
    Accessible.ignored: true
    Text {
        anchors.centerIn: parent
        text: Zeit.initialen(parent.name, parent.adresse)
        color: "#ffffff"
        font.family: Optik.schrift
        font.pixelSize: Math.round(parent.width * 0.4)
        font.weight: Font.DemiBold
    }
}
