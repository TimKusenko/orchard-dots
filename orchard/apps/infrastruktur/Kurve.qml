import QtQuick
import qs.dienste

// Kleine Kurve. punkte: [[zeit, wert|null], …]; Lücken bleiben Lücken.
Canvas {
    id: wurzel
    property var punkte: []
    property color farbe: Optik.akzent
    property real spanne: 0 // Sekunden, 0 = von selbst
    property real hoechstens: 0 // oberes Ende, 0 = von selbst
    onPunkteChanged: requestPaint()
    onFarbeChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const c = getContext("2d");
        c.reset();
        const l = punkte, gut = l.filter(p => p[1] !== null && p[1] !== undefined);
        if (gut.length < 2)
            return;
        const ende = l[l.length - 1][0], von = spanne > 0 ? ende - spanne : l[0][0];
        const oben = hoechstens > 0 ? hoechstens : Math.max(1, ...gut.map(p => p[1])) * 1.15;
        const x = p => (p[0] - von) / Math.max(1, ende - von) * width, y = p => height - 2 - Math.min(1, p[1] / oben) * (height - 4);
        c.strokeStyle = farbe;
        c.lineWidth = 1.6;
        c.lineJoin = "round";
        c.beginPath();
        let unten = false;
        for (const p of l) {
            if (p[1] === null || p[1] === undefined) {
                unten = false;
                continue;
            }
            if (unten)
                c.lineTo(x(p), y(p));
            else
                c.moveTo(x(p), y(p));
            unten = true;
        }
        c.stroke();
    }
}
