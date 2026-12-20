import QtQuick
import qs.dienste
import qs.bausteine

// Energieprofil als Pille mit Feldern. knapp: nur Symbole.
Rectangle {
    id: wurzel

    property bool knapp: false
    implicitHeight: 38
    radius: height / 2
    color: Optik.beruehrt
    Row {
        id: reihe
        // Jeder Name bekommt gleich viel Luft, auch der lange.
        readonly property real rest: (width - Array.from(children).reduce((b, k) => b + (k.modelData ? k.implicitWidth : 0), 0)) / Energie.profile.length
        anchors.fill: parent
        anchors.margins: 3
        Repeater {
            model: Energie.profile
            Knopf {
                required property var modelData
                width: implicitWidth + reihe.rest
                height: parent.height
                radius: height / 2
                flach: true
                symbol: modelData.symbol
                text: wurzel.knapp ? "" : Sprache.t(modelData.de, modelData.en)
                aktiv: Energie.profil.id === modelData.id
                Accessible.name: Sprache.t(modelData.de, modelData.en)
                onGedrueckt: Energie.setzeProfil(modelData.id)
            }
        }
    }
}
