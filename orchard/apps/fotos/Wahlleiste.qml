import QtQuick
import qs.dienste
import qs.bausteine

// Umschalter mit wenigen Stufen nebeneinander, z. B. Jahre | Monate | Tage. werte: [[wert, de, en], …]
Rectangle {
    id: wurzel

    property var werte: []
    property string wert: ""
    signal gewaehlt(string wert)

    implicitWidth: reihe.implicitWidth + 6
    implicitHeight: 32
    radius: height / 2
    color: Optik.dunkel ? Optik.erhoben : Qt.rgba(0, 0, 0, 0.055)
    Accessible.role: Accessible.PageTabList

    Row {
        id: reihe
        anchors.centerIn: parent
        spacing: 0
        Repeater {
            model: wurzel.werte
            Rectangle {
                id: stufe
                required property var modelData
                readonly property bool an: wurzel.wert === modelData[0]
                width: text.implicitWidth + 26
                height: wurzel.height - 6
                radius: height / 2
                color: an ? Optik.akzent : maus.containsMouse ? Optik.beruehrt : "transparent"
                Behavior on color {
                    ColorAnimation {
                        duration: Bewegung.effekt
                    }
                }
                Accessible.role: Accessible.PageTab
                Accessible.name: text.text
                Accessible.selected: an
                Schrift {
                    id: text
                    anchors.centerIn: parent
                    text: Sprache.t(stufe.modelData[1], stufe.modelData[2])
                    groesse: Optik.klein + 1
                    font.weight: stufe.an ? Font.DemiBold : Font.Normal
                    color: stufe.an ? Optik.aufAkzent : Optik.text
                }
                MouseArea {
                    id: maus
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: wurzel.gewaehlt(stufe.modelData[0])
                }
            }
        }
    }
}
