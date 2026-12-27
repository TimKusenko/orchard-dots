import QtQuick
import qs.dienste
import qs.bausteine

// Linie für Werte mit Lücken (Gewicht, Ruhepuls): punkte [{ x: 0…1, wert, text }], optional gestrichelte Ziellinie.
Item {
    id: wurzel

    property var punkte: []
    property real ziel: 0
    property color farbe: Optik.akzent
    property var zeige: w => Alltag.zahl(w, 1)
    property int gewaehlt: -1
    readonly property var _w: punkte.map(p => p.wert).concat(ziel > 0 ? [ziel] : [])
    readonly property real tief: _w.length ? Math.min(..._w) : 0
    readonly property real hoch: _w.length ? Math.max(..._w) : 1
    readonly property real spanne: Math.max(1, hoch - tief) * 1.25
    readonly property real unten: tief - (spanne - (hoch - tief)) / 2
    implicitHeight: 150

    function yVon(w) {
        return 10 + (height - 30) * (1 - (w - unten) / spanne);
    }

    Accessible.role: Accessible.Chart
    Accessible.name: punkte.map(p => p.text + ": " + zeige(p.wert)).join(", ")

    onPunkteChanged: leinwand.requestPaint()
    onWidthChanged: leinwand.requestPaint()
    onHeightChanged: leinwand.requestPaint()
    Connections {
        target: Optik
        function onAkzentChanged() {
            leinwand.requestPaint();
        }
        function onDunkelChanged() {
            leinwand.requestPaint();
        }
    }

    Canvas {
        id: leinwand
        anchors.fill: parent
        renderStrategy: Canvas.Cooperative
        onPaint: {
            const c = getContext("2d");
            c.reset();
            const p = wurzel.punkte;
            if (wurzel.ziel > 0) {
                c.strokeStyle = String(Optik.leise);
                c.lineWidth = 1.5;
                c.setLineDash([4, 4]);
                c.beginPath();
                c.moveTo(0, wurzel.yVon(wurzel.ziel));
                c.lineTo(width, wurzel.yVon(wurzel.ziel));
                c.stroke();
                c.setLineDash([]);
            }
            if (p.length === 0)
                return;
            // Fläche unter der Linie, sanft auslaufend
            const g = c.createLinearGradient(0, 0, 0, height);
            g.addColorStop(0, Qt.alpha(wurzel.farbe, 0.22));
            g.addColorStop(1, Qt.alpha(wurzel.farbe, 0));
            c.beginPath();
            c.moveTo(p[0].x * width, height - 20);
            for (const q of p)
                c.lineTo(q.x * width, wurzel.yVon(q.wert));
            c.lineTo(p[p.length - 1].x * width, height - 20);
            c.closePath();
            c.fillStyle = g;
            c.fill();
            c.beginPath();
            p.forEach((q, i) => i === 0 ? c.moveTo(q.x * width, wurzel.yVon(q.wert)) : c.lineTo(q.x * width, wurzel.yVon(q.wert)));
            c.strokeStyle = String(wurzel.farbe);
            c.lineWidth = 2.5;
            c.lineJoin = "round";
            c.stroke();
            if (p.length < 40) {
                c.fillStyle = String(wurzel.farbe);
                for (const q of p) {
                    c.beginPath();
                    c.arc(q.x * width, wurzel.yVon(q.wert), 3, 0, Math.PI * 2);
                    c.fill();
                }
            }
        }
    }
    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        function naechster(mx) {
            let b = -1, d = 1e9;
            wurzel.punkte.forEach((q, i) => {
                const e = Math.abs(q.x * width - mx);
                if (e < d) {
                    d = e;
                    b = i;
                }
            });
            return b;
        }
        onPositionChanged: m => wurzel.gewaehlt = naechster(m.x)
        onPressed: m => wurzel.gewaehlt = naechster(m.x)
        onExited: wurzel.gewaehlt = -1
    }
    Rectangle {
        readonly property var q: wurzel.punkte[wurzel.gewaehlt] ?? null
        visible: q !== null
        x: q ? q.x * wurzel.width - 5 : 0
        y: q ? wurzel.yVon(q.wert) - 5 : 0
        width: 10
        height: 10
        radius: 5
        color: wurzel.farbe
        border.color: Optik.erhoben
        border.width: 2
    }
    Rectangle {
        readonly property var q: wurzel.punkte[wurzel.gewaehlt] ?? null
        visible: q !== null
        width: verlaufBlase.implicitWidth + 16
        height: 26
        radius: 8
        color: Optik.erhoben
        border.color: Optik.kartenLinie
        x: q ? Math.max(0, Math.min(wurzel.width - width, q.x * wurzel.width - width / 2)) : 0
        y: -8
        Schrift {
            id: verlaufBlase
            anchors.centerIn: parent
            text: parent.q ? parent.q.text + " · " + wurzel.zeige(parent.q.wert) : ""
            groesse: Optik.klein
        }
    }
    Schrift {
        anchors.bottom: parent.bottom
        text: wurzel.punkte.length ? wurzel.punkte[0].text : ""
        leise: true
        groesse: Optik.klein - 1
    }
    Schrift {
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        text: wurzel.punkte.length > 1 ? wurzel.punkte[wurzel.punkte.length - 1].text : ""
        leise: true
        groesse: Optik.klein - 1
    }
}
