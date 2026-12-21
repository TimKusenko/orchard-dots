import QtQuick
import qs.dienste
import qs.bausteine

// Energieprofil als Segment-Pille mit gleich breiten, beschrifteten Feldern.
// knapp: nur Text in kleiner Schrift (für schmale Karten), sonst Symbol und Text.
Rectangle {
    id: wurzel

    property bool knapp: false
    implicitHeight: 38
    radius: height / 2
    color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.06)
    border.width: 1
    border.color: Optik.kartenLinie
    Row {
        id: reihe
        anchors.fill: parent
        anchors.margins: 3
        Repeater {
            model: Energie.profile
            Rectangle {
                id: feld
                required property var modelData
                readonly property bool gewaehlt: Energie.profil.id === modelData.id
                width: reihe.width / Energie.profile.length
                height: reihe.height
                radius: height / 2
                color: gewaehlt ? Optik.akzent : maus.containsMouse ? Optik.beruehrt : "transparent"
                activeFocusOnTab: true
                Accessible.role: Accessible.RadioButton
                Accessible.name: Sprache.t(modelData.de, modelData.en)
                Accessible.checked: gewaehlt
                Keys.onSpacePressed: Energie.setzeProfil(modelData.id)
                Keys.onReturnPressed: Energie.setzeProfil(modelData.id)
                border.width: activeFocus ? 2 : 0
                border.color: Optik.text
                Behavior on color {
                    ColorAnimation {
                        duration: Bewegung.effekt
                    }
                }
                Row {
                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, feld.width - 10)
                    spacing: 5
                    Symbol {
                        visible: !wurzel.knapp
                        anchors.verticalCenter: parent.verticalCenter
                        name: feld.modelData.symbol
                        voll: feld.gewaehlt
                        color: feld.gewaehlt ? Optik.aufAkzent : Optik.text
                    }
                    Schrift {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, feld.width - 10 - (wurzel.knapp ? 0 : 23))
                        text: Sprache.t(feld.modelData.de, feld.modelData.en)
                        groesse: wurzel.knapp ? Optik.klein : Optik.gross
                        font.weight: feld.gewaehlt ? Font.DemiBold : Font.Normal
                        color: feld.gewaehlt ? Optik.aufAkzent : Optik.text
                    }
                }
                MouseArea {
                    id: maus
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        Klang.spiele("klick");
                        Energie.setzeProfil(feld.modelData.id);
                    }
                }
            }
        }
    }
}
