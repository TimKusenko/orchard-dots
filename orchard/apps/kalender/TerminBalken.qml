import QtQuick
import qs.dienste
import qs.bausteine
import "zeit.js" as Z

// Ganztägiger oder mehrtägiger Termin als Balken. Waagrecht ziehen verschiebt um ganze Tage.
Item {
    id: wurzel

    required property var kal
    required property var t
    property real spalteB: 100
    property int dTage: 0
    readonly property bool gewaehlt: kal.gewaehlt === t.uid + t.instanz

    z: maus.zieht ? 100 : 1
    transform: Translate {
        x: wurzel.dTage * wurzel.spalteB
    }
    Rectangle {
        anchors.fill: parent
        radius: 6
        color: wurzel.gewaehlt || maus.zieht ? wurzel.t.farbe : Qt.alpha(wurzel.t.farbe, Optik.dunkel ? 0.3 : 0.2)
        border.width: 1
        border.color: Qt.alpha(wurzel.t.farbe, Optik.dunkel ? 0.4 : 0.32)
        Schrift {
            x: 8
            width: parent.width - 12
            anchors.verticalCenter: parent.verticalCenter
            text: (wurzel.t.ganztag ? "" : Z.spanne(wurzel.t).slice(0, 5) + "  ") + wurzel.t.titel
            stufe: "klein"
            leise: false
            font.weight: Font.DemiBold
            color: wurzel.gewaehlt || maus.zieht ? "#ffffff" : Optik.dunkel ? Qt.lighter(wurzel.t.farbe, 1.75) : Qt.darker(wurzel.t.farbe, 1.8)
        }
    }
    MouseArea {
        id: maus
        property bool zieht: false
        property real ab: 0
        anchors.fill: parent
        cursorShape: Qt.PointingHandCursor
        preventStealing: true
        onPressed: e => {
            ab = mapToItem(null, e.x, e.y).x;
            zieht = false;
        }
        onPositionChanged: e => {
            if (wurzel.t.nurLesen)
                return;
            const dx = mapToItem(null, e.x, e.y).x - ab;
            if (!zieht && Math.abs(dx) > 12)
                zieht = true;
            if (zieht)
                wurzel.dTage = Math.round(dx / wurzel.spalteB);
        }
        onReleased: {
            if (zieht) {
                const d = wurzel.dTage;
                zieht = false;
                wurzel.dTage = 0;
                if (d !== 0)
                    wurzel.kal.verschiebe(wurzel.t, d * 1440, 0);
            } else
                wurzel.kal.oeffne(wurzel.t, wurzel);
        }
        onDoubleClicked: wurzel.kal.bearbeite(wurzel.t)
    }
}
