import QtQuick
import qs.dienste
import qs.bausteine

// Umschalter aus Pillen (Kalender, Uhr): werte = [[id, deutsch, englisch, symbol], …]
Rectangle {
    id: wurzel

    property var werte: []
    property string wert: ""
    property bool knapp: false // eng: nur die Symbole, die Namen sagt der Bildschirmleser
    signal gewaehlt(string id)

    implicitWidth: reihe.implicitWidth + 8
    implicitHeight: 34
    radius: height / 2
    color: Optik.erhoben
    border.width: Optik.glas ? 1 : 0
    border.color: Optik.kartenLinie

    Row {
        id: reihe
        x: 4
        anchors.verticalCenter: parent.verticalCenter
        Repeater {
            model: wurzel.werte
            Rectangle {
                id: pille
                required property var modelData
                readonly property bool an: wurzel.wert === modelData[0]
                width: inhalt.implicitWidth + (wurzel.knapp ? 22 : 28)
                height: wurzel.height - 8
                radius: height / 2
                color: an ? Optik.akzent : maus.pressed ? Optik.beruehrt : maus.containsMouse ? (Optik.dunkel ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.06)) : "transparent"
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: beschriftung.text
                Accessible.checked: an
                Keys.onSpacePressed: wurzel.gewaehlt(modelData[0])
                Keys.onReturnPressed: wurzel.gewaehlt(modelData[0])
                Fokusring {
                    an: pille.activeFocus
                    rundung: pille.radius
                    abstand: 2
                }
                Behavior on color {
                    ColorAnimation {
                        duration: Bewegung.effekt
                    }
                }
                Row {
                    id: inhalt
                    anchors.centerIn: parent
                    spacing: 6
                    Symbol {
                        visible: (pille.modelData[3] ?? "") !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        name: pille.modelData[3] ?? ""
                        groesse: 17
                        voll: pille.an
                        color: pille.an ? Optik.aufAkzent : Optik.text
                    }
                    Schrift {
                        id: beschriftung
                        visible: !wurzel.knapp || (pille.modelData[3] ?? "") === ""
                        anchors.verticalCenter: parent.verticalCenter
                        text: Sprache.t(pille.modelData[1], pille.modelData[2])
                        font.weight: pille.an ? Font.DemiBold : Font.Normal
                        color: pille.an ? Optik.aufAkzent : Optik.text
                    }
                }
                MouseArea {
                    id: maus
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        Klang.spiele("klick");
                        wurzel.gewaehlt(pille.modelData[0]);
                    }
                }
            }
        }
    }
}
