import QtQuick
import QtQuick.Controls
import qs.dienste
import qs.bausteine

// Seite mit Überschrift, Filter und einer langen Liste.
Item {
    id: wurzel

    property alias titel: kopf.titel
    property alias aktionen: kopf.aktionen
    property alias model: liste.model
    property alias delegate: liste.delegate
    property string leer: ""
    property bool geladen: true
    property var filter: [] // [[wert, de, en], …]
    property string wahl: filter.length > 0 ? filter[0][0] : ""
    property string unten: ""

    anchors.fill: parent

    Kopf {
        id: kopf
        x: 24
        y: 18
        width: parent.width - 48
    }
    Flow {
        id: reihe
        anchors {
            top: kopf.bottom
            left: parent.left
            right: parent.right
            margins: 24
            topMargin: wurzel.filter.length > 0 ? 12 : 0
        }
        spacing: 6
        Repeater {
            model: wurzel.filter
            Knopf {
                required property var modelData
                text: Sprache.t(modelData[1], modelData[2])
                aktiv: wurzel.wahl === modelData[0]
                onGedrueckt: wurzel.wahl = modelData[0]
            }
        }
    }
    ListView {
        id: liste
        anchors {
            top: reihe.bottom
            left: parent.left
            right: parent.right
            bottom: fuss.top
            margins: 24
            topMargin: 14
            bottomMargin: 10
        }
        clip: true
        spacing: 6
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
    }
    Schrift {
        id: fuss
        x: 24
        width: parent.width - 48
        anchors.bottom: parent.bottom
        anchors.bottomMargin: text !== "" ? 14 : 0
        height: text !== "" ? implicitHeight : 0
        text: wurzel.unten
        leise: true
        groesse: Optik.klein
        horizontalAlignment: Text.AlignRight
    }
    Schrift {
        anchors.centerIn: liste
        width: Math.min(420, liste.width)
        visible: wurzel.geladen && liste.count === 0
        text: wurzel.leer
        leise: true
        wrapMode: Text.Wrap
        horizontalAlignment: Text.AlignHCenter
    }
}
