import QtQuick
import qs.dienste
import qs.bausteine

// Emojis als Raster. Pfeile bewegen, Enter kopiert.
GridView {
    id: gitter

    property var emojis: []
    readonly property var jetzt: emojis[currentIndex] ?? null
    signal genommen

    readonly property int spalten: Math.max(6, Math.floor(width / 50))
    cellWidth: width / spalten
    cellHeight: 48
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    model: emojis.length
    onEmojisChanged: {
        currentIndex = 0;
        positionViewAtBeginning();
    }
    function bewege(dx, dy) {
        currentIndex = Math.max(0, Math.min(count - 1, currentIndex + dx + dy * spalten));
        positionViewAtIndex(currentIndex, GridView.Contain);
    }
    delegate: Item {
        id: zelle
        required property int index
        readonly property var e: gitter.emojis[index] ?? ({ z: "", n: "" })
        width: gitter.cellWidth
        height: gitter.cellHeight
        Accessible.role: Accessible.Button
        Accessible.name: e.n
        Rectangle {
            anchors.centerIn: parent
            width: 44
            height: 44
            radius: 14
            color: gitter.currentIndex === zelle.index ? Qt.alpha(Optik.akzent, 0.45) : maus.containsMouse ? Optik.beruehrt : "transparent"
        }
        Text {
            anchors.centerIn: parent
            text: zelle.e.z
            color: Optik.text
            font.pixelSize: 26
        }
        MouseArea {
            id: maus
            anchors.fill: parent
            hoverEnabled: true
            onClicked: {
                gitter.currentIndex = zelle.index;
                gitter.genommen();
            }
        }
    }
    Schrift {
        anchors.centerIn: parent
        visible: gitter.count === 0
        leise: true
        text: Sprache.t("Kein Emoji gefunden.", "No emoji found.")
    }
}
