import QtQuick
import qs.dienste

// Die letzten Prüfungen als schmale Balken: grün = erreichbar (Höhe nach dem Wert), rot = nicht erreichbar.
// Freie Plätze links, solange es noch nicht genug Messungen gibt. Gemalt wird nur, wenn neue Punkte kommen.
Canvas {
    id: wurzel
    property var punkte: [] // [[zeit, wert|null, 1|0], …]
    property bool pausiert: false
    readonly property int anzahl: Math.max(8, Math.floor((width + 2) / 7))
    onPunkteChanged: requestPaint()
    onPausiertChanged: requestPaint()
    onWidthChanged: requestPaint()
    onHeightChanged: requestPaint()
    onPaint: {
        const c = getContext("2d");
        c.reset();
        const l = punkte.slice(-anzahl), n = anzahl, schritt = width / n, b = Math.max(2, schritt - 2);
        const werte = l.filter(p => Infra.erreichbar(p) && typeof p[1] === "number").map(p => p[1]);
        const oben = werte.length > 0 ? Math.max(...werte) : 1;
        const leer = Optik.dunkel ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.07);
        for (let i = 0; i < n; i++) {
            const p = l[i - (n - l.length)];
            let h = height, f = leer;
            if (p !== undefined) {
                if (!Infra.erreichbar(p))
                    f = Optik.warnung;
                else {
                    f = pausiert ? Optik.leise : Optik.gut;
                    // Ohne Wert (z. B. Zähler ohne Leistung) ein voller Balken; sonst mindestens ein Drittel hoch.
                    h = typeof p[1] === "number" && oben > 0 ? height * (0.35 + 0.65 * Math.min(1, p[1] / oben)) : height;
                }
            }
            c.fillStyle = f;
            c.globalAlpha = p === undefined ? 1 : 0.85;
            c.beginPath();
            c.roundedRect(i * schritt + (schritt - b) / 2, height - h, b, h, Math.min(1.5, b / 2), Math.min(1.5, b / 2));
            c.fill();
        }
    }
}
