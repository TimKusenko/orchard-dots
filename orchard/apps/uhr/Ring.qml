import QtQuick
import qs.dienste

// Fortschrittsring für Timer und Fokus. Malt nur neu, wenn sich `anteil` ändert – die Seiten geben ihn
// in ganzen Sekunden weiter, so bleibt es bei höchstens einem Bild je Sekunde und Ring.
Canvas {
    id: wurzel

    property real anteil: 0
    property real staerke: 7
    property color farbe: Optik.akzent
    property color grund: Optik.linie
    onAnteilChanged: requestPaint()
    onFarbeChanged: requestPaint()
    onGrundChanged: requestPaint()
    onWidthChanged: requestPaint()
    renderStrategy: Canvas.Cooperative
    onPaint: {
        const c = getContext("2d");
        c.reset();
        const r = Math.min(width, height) / 2 - staerke / 2 - 1, m = width / 2;
        c.lineWidth = staerke;
        c.lineCap = "round";
        c.strokeStyle = grund;
        c.beginPath();
        c.arc(m, height / 2, r, 0, 2 * Math.PI);
        c.stroke();
        if (anteil <= 0)
            return;
        c.strokeStyle = farbe;
        c.beginPath();
        c.arc(m, height / 2, r, -Math.PI / 2, -Math.PI / 2 + 2 * Math.PI * Math.min(1, anteil));
        c.stroke();
    }
}
