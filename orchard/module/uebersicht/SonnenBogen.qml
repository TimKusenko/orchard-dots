import QtQuick
import qs.dienste
import qs.bausteine
import "../karten/himmel.js" as Himmel

// Weg der Sonne über den Tag als Bogen: gestrichelt der ganze Tag, kräftig das schon Gegangene, die Sonne jetzt.
// Darunter Auf- und Untergang und wie lange es noch hell ist. Zeichnet einmal je Minute neu.
Item {
    id: wurzel

    property var daten: null
    property real _minute: Himmel.ortMinuten(Date.now(), daten?.versatz)
    readonly property var l: Himmel.lage(_minute, Himmel.minuten(daten?.auf), Himmel.minuten(daten?.unter))
    readonly property bool hell: _minute >= l.auf && _minute < l.unter
    readonly property color sonne: Qt.hsla(0.11, 0.95, Optik.dunkel ? 0.62 : 0.52, 1)
    readonly property real horizont: height - 30
    readonly property real rx: width / 2 - 30
    readonly property real ry: Math.min(horizont - 10, rx * 0.55)
    function ort(t) {
        const w = Math.PI * (1 - t);
        return Qt.point(width / 2 + rx * Math.cos(w), horizont - ry * Math.sin(w));
    }

    Timer {
        interval: 60000
        running: wurzel.visible
        repeat: true
        onTriggered: wurzel._minute = Himmel.ortMinuten(Date.now(), wurzel.daten?.versatz)
    }

    Canvas {
        id: bild
        anchors.fill: parent
        readonly property var bei: [wurzel.l.anteil, wurzel.hell, Optik.akzent, Optik.linie, wurzel.width, wurzel.height]
        onBeiChanged: requestPaint()
        onPaint: {
            const c = getContext("2d");
            c.reset();
            const n = 48, t = wurzel.hell ? wurzel.l.anteil : wurzel._minute >= wurzel.l.unter ? 1 : 0;
            const bogen = (von, bis) => {
                c.beginPath();
                for (let i = 0; i <= n; i++) {
                    const p = wurzel.ort(von + (bis - von) * i / n);
                    i === 0 ? c.moveTo(p.x, p.y) : c.lineTo(p.x, p.y);
                }
            };
            // Horizont
            c.strokeStyle = Optik.linie;
            c.lineWidth = 1;
            c.beginPath();
            c.moveTo(12, wurzel.horizont);
            c.lineTo(width - 12, wurzel.horizont);
            c.stroke();
            // Ganzer Weg gestrichelt
            c.setLineDash([3, 4]);
            c.lineWidth = 1.5;
            bogen(0, 1);
            c.stroke();
            c.setLineDash([]);
            // Schon gegangen: mit weichem Schein darunter
            if (t > 0) {
                bogen(0, t);
                const e = wurzel.ort(t);
                c.lineTo(e.x, wurzel.horizont);
                c.lineTo(wurzel.ort(0).x, wurzel.horizont);
                c.closePath();
                const g = c.createLinearGradient(0, wurzel.horizont - wurzel.ry, 0, wurzel.horizont);
                g.addColorStop(0, Qt.alpha(wurzel.sonne, 0.28));
                g.addColorStop(1, Qt.alpha(wurzel.sonne, 0.02));
                c.fillStyle = g;
                c.fill();
                bogen(0, t);
                c.strokeStyle = wurzel.sonne;
                c.lineWidth = 2.5;
                c.lineCap = "round";
                c.stroke();
            }
        }
    }
    // Die Sonne jetzt (nachts klein und blass am Rand)
    Rectangle {
        readonly property point p: wurzel.ort(wurzel.hell ? wurzel.l.anteil : wurzel._minute >= wurzel.l.unter ? 1 : 0)
        width: wurzel.hell ? 14 : 9
        height: width
        radius: width / 2
        x: p.x - width / 2
        y: p.y - height / 2
        color: wurzel.hell ? wurzel.sonne : Optik.leise
        border.width: wurzel.hell ? 3 : 0
        border.color: Qt.alpha(wurzel.sonne, 0.35)
    }
    Schrift {
        x: 10
        y: wurzel.horizont + 7
        text: "↑ " + (wurzel.daten?.auf ?? "")
        groesse: Optik.klein
        font.weight: Font.DemiBold
        font.features: ({ tnum: 1 })
    }
    Schrift {
        anchors.horizontalCenter: parent.horizontalCenter
        y: wurzel.horizont + 7
        width: wurzel.width - 120
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        leise: true
        groesse: Optik.klein
        text: {
            const m = wurzel._minute, l = wurzel.l;
            if (wurzel.hell)
                return Sprache.t("Noch " + Himmel.dauer(l.unter - m) + " hell", Himmel.dauer(l.unter - m) + " of daylight left");
            if (m < l.auf)
                return Sprache.t("Aufgang in " + Himmel.dauer(l.auf - m), "Sunrise in " + Himmel.dauer(l.auf - m));
            return Sprache.t("Tag: " + Himmel.dauer(l.unter - l.auf), "Day: " + Himmel.dauer(l.unter - l.auf));
        }
    }
    Schrift {
        anchors.right: parent.right
        anchors.rightMargin: 10
        y: wurzel.horizont + 7
        text: "↓ " + (wurzel.daten?.unter ?? "")
        groesse: Optik.klein
        font.weight: Font.DemiBold
        font.features: ({ tnum: 1 })
    }
}
