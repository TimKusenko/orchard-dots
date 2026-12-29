import QtQuick
import qs.dienste

// Kurve. punkte: [[zeit, wert|null, …], …]; Lücken bleiben Lücken.
// Mit `flaeche` weich gefüllt, mit `raster` feine Linien für oben/Mitte; `zeiger` (x in Pixeln, -1 = aus) markiert den nächsten Punkt.
Canvas {
    id: wurzel
    property var punkte: []
    property color farbe: Optik.akzent
    property real spanne: 0 // Sekunden, 0 = von selbst
    property real hoechstens: 0 // oberes Ende, 0 = von selbst
    property bool flaeche: false
    property bool raster: false
    property real zeiger: -1
    readonly property var gut: punkte.filter(p => typeof p[1] === "number")
    readonly property real ende: punkte.length > 0 ? punkte[punkte.length - 1][0] : 0
    readonly property real von: spanne > 0 ? ende - spanne : punkte.length > 0 ? punkte[0][0] : 0
    readonly property real oben: hoechstens > 0 ? hoechstens : Math.max(1, ...gut.map(p => p[1])) * 1.15

    function xVon(p) {
        return (p[0] - von) / Math.max(1, ende - von) * width;
    }
    function yVon(p) {
        return height - 2 - Math.min(1, p[1] / oben) * (height - 4);
    }
    // Der Punkt mit Wert, der x am nächsten liegt, oder null.
    function naechster(x) {
        let best = null, abstand = 1e9;
        for (const p of gut) {
            const d = Math.abs(xVon(p) - x);
            if (d < abstand) {
                abstand = d;
                best = p;
            }
        }
        return best;
    }
    onPunkteChanged: requestPaint()
    onFarbeChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onZeigerChanged: requestPaint()
    onPaint: {
        const c = getContext("2d");
        c.reset();
        if (raster) {
            c.strokeStyle = Optik.linie;
            c.lineWidth = 1;
            c.setLineDash([3, 4]);
            for (const t of [2.5, Math.round(height / 2) + 0.5]) {
                c.beginPath();
                c.moveTo(0, t);
                c.lineTo(width, t);
                c.stroke();
            }
            c.setLineDash([]);
        }
        if (gut.length < 2)
            return;
        // Zusammenhängende Stücke; Lücken (nicht erreichbar) unterbrechen Linie und Fläche.
        const stuecke = [];
        let jetzt = [];
        for (const p of punkte) {
            if (typeof p[1] !== "number") {
                if (jetzt.length > 0)
                    stuecke.push(jetzt);
                jetzt = [];
            } else
                jetzt.push(p);
        }
        if (jetzt.length > 0)
            stuecke.push(jetzt);
        if (flaeche) {
            const v = c.createLinearGradient(0, 0, 0, height);
            v.addColorStop(0, Qt.alpha(farbe, 0.28));
            v.addColorStop(1, Qt.alpha(farbe, 0));
            c.fillStyle = v;
            for (const s of stuecke) {
                if (s.length < 2)
                    continue;
                c.beginPath();
                c.moveTo(xVon(s[0]), height);
                for (const p of s)
                    c.lineTo(xVon(p), yVon(p));
                c.lineTo(xVon(s[s.length - 1]), height);
                c.closePath();
                c.fill();
            }
        }
        c.strokeStyle = farbe;
        c.lineWidth = 1.6;
        c.lineJoin = "round";
        c.beginPath();
        for (const s of stuecke) {
            c.moveTo(xVon(s[0]), yVon(s[0]));
            for (const p of s.slice(1))
                c.lineTo(xVon(p), yVon(p));
        }
        c.stroke();
        const n = zeiger >= 0 ? naechster(zeiger) : null;
        if (n) {
            c.strokeStyle = Optik.leise;
            c.lineWidth = 1;
            c.beginPath();
            c.moveTo(Math.round(xVon(n)) + 0.5, 0);
            c.lineTo(Math.round(xVon(n)) + 0.5, height);
            c.stroke();
            c.fillStyle = farbe;
            c.beginPath();
            c.arc(xVon(n), yVon(n), 3.5, 0, 2 * Math.PI);
            c.fill();
        }
    }
}
