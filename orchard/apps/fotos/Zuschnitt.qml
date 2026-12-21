import QtQuick
import qs.dienste

// Rahmen zum Zuschneiden: innen ziehen verschiebt, die Ecken ändern die Größe.
// schnitt ist in Anteilen (0…1) des gezeigten Bildes.
Item {
    id: wurzel

    property rect schnitt: Qt.rect(0, 0, 1, 1)
    signal geaendert(rect r)

    readonly property real rx: schnitt.x * width
    readonly property real ry: schnitt.y * height
    readonly property real rb: schnitt.width * width
    readonly property real rh: schnitt.height * height
    readonly property real kleinst: 0.06

    function setze(x, y, b, h) {
        b = Math.max(kleinst, Math.min(1, b));
        h = Math.max(kleinst, Math.min(1, h));
        geaendert(Qt.rect(Math.max(0, Math.min(1 - b, x)), Math.max(0, Math.min(1 - h, y)), b, h));
    }

    // Abdunkeln außerhalb
    Repeater {
        model: [[0, 0, wurzel.width, wurzel.ry], [0, wurzel.ry + wurzel.rh, wurzel.width, wurzel.height - wurzel.ry - wurzel.rh], [0, wurzel.ry, wurzel.rx, wurzel.rh], [wurzel.rx + wurzel.rb, wurzel.ry, wurzel.width - wurzel.rx - wurzel.rb, wurzel.rh]]
        Rectangle {
            required property var modelData
            x: modelData[0]
            y: modelData[1]
            width: Math.max(0, modelData[2])
            height: Math.max(0, modelData[3])
            color: Qt.rgba(0, 0, 0, 0.55)
        }
    }
    Rectangle {
        x: wurzel.rx
        y: wurzel.ry
        width: wurzel.rb
        height: wurzel.rh
        color: "transparent"
        border.width: 2
        border.color: "white"
        // Drittel-Linien
        Repeater {
            model: 4
            Rectangle {
                required property int index
                readonly property bool senkrecht: index < 2
                x: senkrecht ? parent.width * (index + 1) / 3 : 0
                y: senkrecht ? 0 : parent.height * (index - 1) / 3
                width: senkrecht ? 1 : parent.width
                height: senkrecht ? parent.height : 1
                color: Qt.rgba(1, 1, 1, 0.35)
            }
        }
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.SizeAllCursor
            property point start
            property rect alt
            onPressed: m => {
                start = mapToItem(wurzel, m.x, m.y);
                alt = wurzel.schnitt;
            }
            onPositionChanged: m => {
                const p = mapToItem(wurzel, m.x, m.y);
                wurzel.setze(alt.x + (p.x - start.x) / wurzel.width, alt.y + (p.y - start.y) / wurzel.height, alt.width, alt.height);
            }
        }
    }
    // Ecken: [links?, oben?]
    Repeater {
        model: [[true, true], [false, true], [true, false], [false, false]]
        Rectangle {
            id: ecke
            required property var modelData
            width: 22
            height: 22
            radius: 11
            color: "white"
            border.width: 2
            border.color: Optik.akzent
            x: (modelData[0] ? wurzel.rx : wurzel.rx + wurzel.rb) - width / 2
            y: (modelData[1] ? wurzel.ry : wurzel.ry + wurzel.rh) - height / 2
            MouseArea {
                anchors.fill: parent
                anchors.margins: -8
                cursorShape: ecke.modelData[0] === ecke.modelData[1] ? Qt.SizeFDiagCursor : Qt.SizeBDiagCursor
                onPositionChanged: m => {
                    const p = mapToItem(wurzel, m.x, m.y);
                    const s = wurzel.schnitt, px = Math.max(0, Math.min(1, p.x / wurzel.width)), py = Math.max(0, Math.min(1, p.y / wurzel.height));
                    const l = ecke.modelData[0] ? Math.min(px, s.x + s.width - wurzel.kleinst) : s.x;
                    const r = ecke.modelData[0] ? s.x + s.width : Math.max(px, s.x + wurzel.kleinst);
                    const o = ecke.modelData[1] ? Math.min(py, s.y + s.height - wurzel.kleinst) : s.y;
                    const u = ecke.modelData[1] ? s.y + s.height : Math.max(py, s.y + wurzel.kleinst);
                    wurzel.geaendert(Qt.rect(l, o, r - l, u - o));
                }
            }
        }
    }
}
