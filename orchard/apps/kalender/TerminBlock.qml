import QtQuick
import qs.dienste
import qs.bausteine
import "zeit.js" as Z

// Ein Termin mit Uhrzeit im Stundenraster. Ziehen verschiebt (Raster 15 min, auch auf andere Tage),
// die untere Kante ändert die Dauer, ein Klick öffnet ihn.
Item {
    id: wurzel

    required property var kal
    required property var t
    property real stunde: 48
    property real spalteB: 100
    property int tageLinks: 0
    property int tageRechts: 0
    property int raster: 15
    property bool vorbei: false // schon vorbei: blasser (Einstellungen → Kalender)
    property real dy: 0
    property real dh: 0
    property int dTage: 0
    readonly property bool zieht: maus.zieht || kante.zieht
    readonly property bool gewaehlt: kal.gewaehlt === t.uid + t.instanz
    readonly property color farbe: t.farbe

    z: zieht ? 100 : gewaehlt ? 10 : 1
    transform: Translate {
        x: wurzel.dTage * wurzel.spalteB
        y: wurzel.dy
    }
    opacity: t.status === "CANCELLED" ? 0.5 : vorbei && !gewaehlt && !zieht ? 0.55 : 1

    Rectangle {
        width: parent.width
        height: parent.height + wurzel.dh
        radius: 7
        color: wurzel.gewaehlt || wurzel.zieht ? wurzel.farbe : Qt.alpha(wurzel.farbe, Optik.dunkel ? 0.26 : 0.17)
        border.width: 1
        border.color: wurzel.zieht ? Qt.lighter(wurzel.farbe, 1.3) : Qt.alpha(wurzel.farbe, Optik.dunkel ? 0.35 : 0.3)
        Rectangle {
            width: 3
            height: parent.height - 8
            x: 4
            y: 4
            radius: 1.5
            color: wurzel.farbe
            visible: !wurzel.gewaehlt && !wurzel.zieht
        }
        Column {
            x: 10
            y: 3
            width: parent.width - 14
            height: parent.height - 6
            clip: true
            Schrift {
                width: parent.width
                text: wurzel.t.titel
                stufe: "klein"
                leise: false
                font.weight: Font.DemiBold
                color: wurzel.gewaehlt || wurzel.zieht ? "#ffffff" : Optik.dunkel ? Qt.lighter(wurzel.farbe, 1.75) : Qt.darker(wurzel.farbe, 1.8)
                wrapMode: parent.height > 34 ? Text.Wrap : Text.NoWrap
                maximumLineCount: 2
            }
            Schrift {
                visible: parent.height > 30
                width: parent.width
                text: {
                    if (!wurzel.zieht)
                        return Z.spanne(wurzel.t) + (wurzel.t.ort !== "" ? " · " + wurzel.t.ort : "");
                    const s = new Date(+Z.lies(wurzel.t.beginn) + wurzel.minuten(wurzel.dy) * 60000);
                    const e = new Date(+Z.lies(wurzel.t.ende) + (wurzel.minuten(wurzel.dy) + wurzel.minuten(wurzel.dh)) * 60000);
                    return Z.zz(s.getHours()) + ":" + Z.zz(s.getMinutes()) + " – " + Z.zz(e.getHours()) + ":" + Z.zz(e.getMinutes());
                }
                stufe: "klein"
                groesse: Optik.klein - 1
                font.features: ({ tnum: 1 })
                color: wurzel.gewaehlt || wurzel.zieht ? Qt.rgba(1, 1, 1, 0.85) : Optik.leise
            }
        }
        Symbol {
            visible: wurzel.t.wiederholt && parent.width > 60
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 3
            name: "repeat"
            groesse: 12
            color: wurzel.gewaehlt ? "#ffffff" : Optik.leise
        }
    }
    function minuten(px) {
        return Z.runde(px / stunde * 60, raster);
    }
    MouseArea {
        id: maus
        property bool zieht: false
        property point ab
        anchors.fill: parent
        anchors.bottomMargin: 6
        cursorShape: zieht ? Qt.ClosedHandCursor : Qt.PointingHandCursor
        preventStealing: true
        onPressed: e => {
            ab = mapToItem(wurzel.parent, e.x, e.y);
            zieht = false;
        }
        onPositionChanged: e => {
            if (wurzel.t.nurLesen)
                return;
            const p = mapToItem(wurzel.parent, e.x, e.y);
            if (!zieht && (Math.abs(p.y - ab.y) > 6 || Math.abs(p.x - ab.x) > 12))
                zieht = true;
            if (zieht) {
                wurzel.dy = wurzel.minuten(p.y - ab.y) / 60 * wurzel.stunde;
                wurzel.dTage = Math.max(-wurzel.tageLinks, Math.min(wurzel.tageRechts, Math.round((p.x - ab.x) / wurzel.spalteB)));
            }
        }
        onReleased: {
            if (zieht) {
                const m = wurzel.minuten(wurzel.dy), d = wurzel.dTage;
                zieht = false;
                wurzel.dy = 0;
                wurzel.dTage = 0;
                if (m !== 0 || d !== 0)
                    wurzel.kal.verschiebe(wurzel.t, m + d * 1440, 0);
            } else
                wurzel.kal.oeffne(wurzel.t, wurzel);
        }
        onDoubleClicked: wurzel.kal.bearbeite(wurzel.t)
    }
    MouseArea {
        id: kante
        property bool zieht: false
        property real ab: 0
        visible: !wurzel.t.nurLesen
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        height: 7
        cursorShape: Qt.SizeVerCursor
        preventStealing: true
        onPressed: e => {
            ab = mapToItem(wurzel.parent, e.x, e.y).y;
            zieht = true;
        }
        onPositionChanged: e => {
            if (zieht)
                wurzel.dh = Math.max(-wurzel.height + wurzel.stunde / 4, wurzel.minuten(mapToItem(wurzel.parent, e.x, e.y).y - ab) / 60 * wurzel.stunde);
        }
        onReleased: {
            const m = wurzel.minuten(wurzel.dh);
            zieht = false;
            wurzel.dh = 0;
            if (m !== 0)
                wurzel.kal.verschiebe(wurzel.t, 0, m);
        }
    }
}
