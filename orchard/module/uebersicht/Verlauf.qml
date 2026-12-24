import QtQuick
import qs.dienste

// Verlaufskurve mit weichem Schein darunter. Zeichnet nur, wenn neue Werte kommen.
Canvas {
    id: wurzel

    property var reihen: [] // [{ werte: [Zahl …], farbe }]
    property int anzahl: 40
    property real hoechstens: 0 // oberes Ende, 0 = von selbst
    property real mindestens: 1 // kleinste Skala, wenn sie von selbst wächst

    // Auf ganze Prozent der Skala gerundet: was gleich aussähe, wird nicht neu gezeichnet.
    property string _gemalt: ""
    onReihenChanged: {
        const oben = hoechstens > 0 ? hoechstens : Math.max(mindestens, ...reihen.map(r => Math.max(0, ...r.werte))) * 1.1;
        const schluessel = reihen.map(r => r.farbe + ":" + r.werte.slice(-anzahl).map(v => Math.round(v / oben * 100)).join(",")).join("|");
        if (schluessel === _gemalt)
            return;
        _gemalt = schluessel;
        requestPaint();
    }
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const c = getContext("2d");
        c.reset();
        const oben = hoechstens > 0 ? hoechstens : Math.max(mindestens, ...reihen.map(r => Math.max(0, ...r.werte))) * 1.1;
        c.lineWidth = 2;
        c.lineJoin = c.lineCap = "round";
        for (const r of reihen) {
            const w = r.werte.slice(-anzahl);
            if (w.length < 2)
                continue;
            // Am Anfang füllen wenige Werte schon die ganze Breite.
            const x = i => i / (w.length - 1) * width;
            const y = v => height - 2 - Math.max(0, Math.min(1, v / oben)) * (height - 5);
            const linie = () => {
                c.beginPath();
                c.moveTo(x(0), y(w[0]));
                for (let i = 1; i < w.length; i++) {
                    const m = (x(i - 1) + x(i)) / 2;
                    c.bezierCurveTo(m, y(w[i - 1]), m, y(w[i]), x(i), y(w[i]));
                }
            };
            linie();
            c.lineTo(width, height);
            c.lineTo(x(0), height);
            c.closePath();
            const g = c.createLinearGradient(0, 0, 0, height);
            g.addColorStop(0, Qt.alpha(r.farbe, 0.42));
            g.addColorStop(1, Qt.alpha(r.farbe, 0.02));
            c.fillStyle = g;
            c.fill();
            linie();
            c.strokeStyle = r.farbe;
            c.stroke();
        }
    }
}
