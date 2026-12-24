import QtQuick
import QtQuick.Controls
import qs.dienste
import qs.bausteine

// Alben, Künstler oder Listen als großes Raster, seitenweise geladen.
Item {
    id: wurzel

    property string art: "alben"
    property string titel: ""
    property var sortierungen: [] // [[id, Text], …]
    property string sort: sortierungen.length > 0 ? sortierungen[0][0] : "name"
    property var mehr: ({})
    property string leerText: ""
    property string aktionText: "" // zusätzlicher Knopf im Kopf, z. B. „Aus Text …"
    property string aktionSymbol: ""
    signal aktion
    readonly property bool rund: art === "kuenstler"
    readonly property int spalten: Math.max(2, Math.floor((width - 40) / (width > 1100 ? 196 : 172)))

    Seitenliste {
        id: liste
        args: Object.assign({ art: wurzel.art, sort: wurzel.sort }, wurzel.mehr)
    }
    Kopf {
        id: kopf
        x: 24
        width: parent.width - 48
        titel: wurzel.titel
        zusatz: liste.geladen ? liste.anzahl.toLocaleString(Sprache.gebiet, "f", 0) : ""
        Repeater {
            model: wurzel.sortierungen
            Knopf {
                required property var modelData
                height: 30
                flach: wurzel.sort !== modelData[0]
                aktiv: wurzel.sort === modelData[0]
                text: modelData[1]
                onGedrueckt: wurzel.sort = modelData[0]
            }
        }
        Knopf {
            visible: wurzel.aktionText !== ""
            height: 30
            symbol: wurzel.aktionSymbol
            text: wurzel.aktionText
            onGedrueckt: wurzel.aktion()
        }
    }
    GridView {
        id: gitter
        anchors {
            top: kopf.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            topMargin: 14
            leftMargin: 20
            rightMargin: 12
        }
        clip: true
        cellWidth: Math.floor((width - 8) / wurzel.spalten)
        cellHeight: cellWidth + 48
        boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: 400
        keyNavigationEnabled: true
        model: liste.anzahl
        ScrollBar.vertical: ScrollBar {}
        delegate: Item {
            id: zelle
            required property int index
            readonly property var d: (liste.v, liste.zeile(index))
            width: gitter.cellWidth
            height: gitter.cellHeight
            AlbumKachel {
                visible: zelle.d !== null
                x: 8
                width: parent.width - 16
                album: zelle.d
                rund: wurzel.rund
                onOeffnen: Ansicht.oeffne(wurzel.art === "alben" ? "album" : wurzel.art === "listen" ? "liste" : "kuenstler", zelle.d.id)
                onMenue: (x, y) => Ansicht.albumMenue(this, x, y, zelle.d, wurzel.art === "alben" ? "album" : wurzel.art === "listen" ? "liste" : "kuenstler")
            }
        }
    }
    Leer {
        anchors.centerIn: gitter
        visible: liste.geladen && liste.anzahl === 0
        symbol: wurzel.art === "listen" ? "queue_music" : "album"
        titel: Sprache.t("Hier ist noch nichts", "Nothing here yet")
        text: wurzel.leerText
    }
}
