import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Alle Bilder als Gitter auf einer Glasfläche.
Item {
    id: wurzel

    property var liste: []
    property var favoriten: []
    property string gesetzt: ""
    property alias ziel: gitter.currentIndex
    readonly property string mitte: liste[ziel] ?? ""
    property string unterZeiger: ""
    readonly property int spalten: Math.max(2, Math.round(gitter.width / 230))
    signal genommen(string datei)

    function gehe(n) {
        gitter.currentIndex = Math.max(0, Math.min(liste.length - 1, gitter.currentIndex + n));
    }
    function springe(i) {
        gitter.currentIndex = i;
        gitter.positionViewAtIndex(i, GridView.Center);
    }

    GridView {
        id: gitter
        anchors.fill: parent
        anchors.margins: 12
        clip: true
        cellWidth: Math.floor(width / wurzel.spalten)
        cellHeight: Math.round(cellWidth * 0.62)
        cacheBuffer: cellHeight
        boundsBehavior: Flickable.StopAtBounds
        highlightMoveDuration: Bewegung.effekt
        model: ScriptModel {
            values: wurzel.liste
        }
        delegate: Item {
            id: zelle
            required property var modelData
            required property int index
            readonly property bool an: GridView.isCurrentItem
            width: gitter.cellWidth
            height: gitter.cellHeight
            Accessible.role: Accessible.Button
            Accessible.name: modelData.split("/").pop()
            Accessible.onPressAction: wurzel.genommen(modelData)
            Bildkarte {
                anchors.fill: parent
                anchors.margins: maus.containsMouse ? 3 : 6
                Behavior on anchors.margins {
                    NumberAnimation {
                        duration: Bewegung.effekt
                    }
                }
                datei: zelle.modelData
                ladeMass: Qt.size(0, Math.ceil(gitter.cellHeight * Screen.devicePixelRatio))
                dunkel: maus.containsMouse || zelle.an ? 0 : 0.12
                rand: zelle.modelData === wurzel.gesetzt ? Optik.akzent : zelle.an ? "#d9ffffff" : "transparent"
            }
            Symbol {
                anchors {
                    right: parent.right
                    top: parent.top
                    margins: 16
                }
                visible: wurzel.favoriten.indexOf(zelle.modelData) >= 0
                name: "favorite"
                voll: true
                color: "#ffffff"
            }
            MouseArea {
                id: maus
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onEntered: wurzel.unterZeiger = zelle.modelData
                onExited: if (wurzel.unterZeiger === zelle.modelData)
                    wurzel.unterZeiger = ""
                onClicked: {
                    gitter.currentIndex = zelle.index;
                    wurzel.genommen(zelle.modelData);
                }
            }
        }
    }
}
