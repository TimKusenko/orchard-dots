import QtQuick
import qs.dienste
import qs.bausteine
import qs.module.karten

// Temperatur der nächsten 24 Stunden; alle drei Stunden mit Zahl, Symbol und Regenchance.
// Darunter je Stunde ein weicher Balken für die Regenwahrscheinlichkeit.
Item {
    id: wurzel

    property var stunden: []
    property color regenFarbe: Optik.akzent
    readonly property real tief: Math.min(...stunden.map(s => s.genau))
    readonly property real hoch: Math.max(...stunden.map(s => s.genau))
    readonly property int rand: 18
    readonly property int kurveOben: 24
    readonly property int kurveH: Math.max(20, height - kurveOben - 70)
    function ortX(i) {
        return rand + i / Math.max(1, stunden.length - 1) * (width - 2 * rand);
    }
    function ortY(g) {
        return kurveOben + (1 - (g - tief) / Math.max(4, hoch - tief)) * kurveH;
    }

    Canvas {
        id: bild
        width: parent.width
        height: wurzel.kurveOben + wurzel.kurveH + 10
        readonly property var bei: [wurzel.stunden, Optik.akzent, wurzel.regenFarbe]
        onBeiChanged: requestPaint()
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const c = getContext("2d"), s = wurzel.stunden;
            c.reset();
            if (s.length < 2)
                return;
            // Regenwahrscheinlichkeit: runde Balken vom unteren Rand, höchstens 28 px hoch
            const schritt = (width - 2 * wurzel.rand) / (s.length - 1), b = Math.max(3, schritt * 0.5);
            for (let i = 0; i < s.length; i++) {
                const h = Math.round(Math.max(0, Math.min(100, s[i].regen)) / 100 * 28);
                if (h < 2)
                    continue;
                const x = wurzel.ortX(i) - b / 2, y = height - h;
                const rg = c.createLinearGradient(0, y, 0, height);
                rg.addColorStop(0, Qt.alpha(wurzel.regenFarbe, 0.55));
                rg.addColorStop(1, Qt.alpha(wurzel.regenFarbe, 0.12));
                c.fillStyle = rg;
                c.beginPath();
                c.roundedRect(x, y, b, h + b / 2, b / 2, b / 2);
                c.fill();
            }
            const linie = () => {
                c.beginPath();
                c.moveTo(wurzel.ortX(0), wurzel.ortY(s[0].genau));
                for (let i = 1; i < s.length; i++) {
                    const m = (wurzel.ortX(i - 1) + wurzel.ortX(i)) / 2;
                    c.bezierCurveTo(m, wurzel.ortY(s[i - 1].genau), m, wurzel.ortY(s[i].genau), wurzel.ortX(i), wurzel.ortY(s[i].genau));
                }
            };
            linie();
            c.lineTo(wurzel.ortX(s.length - 1), height);
            c.lineTo(wurzel.ortX(0), height);
            c.closePath();
            const g = c.createLinearGradient(0, wurzel.kurveOben, 0, height);
            g.addColorStop(0, Qt.alpha(Optik.akzent, 0.4));
            g.addColorStop(1, Qt.alpha(Optik.akzent, 0));
            c.fillStyle = g;
            c.fill();
            linie();
            c.lineWidth = 2.5;
            c.lineCap = "round";
            c.strokeStyle = Optik.akzent;
            c.stroke();
        }
    }
    Repeater {
        model: wurzel.stunden.filter((s, i) => i % 3 === 0)
        Item {
            id: punkt
            required property var modelData
            required property int index
            x: wurzel.ortX(index * 3)
            height: wurzel.height
            Schrift {
                anchors.horizontalCenter: parent.horizontalCenter
                y: wurzel.ortY(punkt.modelData.genau) - 22
                text: punkt.modelData.grad + "°"
                font.weight: Font.DemiBold
                groesse: Optik.klein + 1
            }
            Rectangle {
                visible: punkt.index === 0
                x: -5
                y: wurzel.ortY(punkt.modelData.genau) - 5
                width: 10
                height: 10
                radius: 5
                color: Optik.text
                border.width: 2.5
                border.color: Optik.akzent
            }
            WetterSymbol {
                anchors.horizontalCenter: parent.horizontalCenter
                y: wurzel.height - 60
                code: punkt.modelData.code
                tag: punkt.modelData.tag
                groesse: 28
            }
            Schrift {
                anchors.horizontalCenter: parent.horizontalCenter
                y: wurzel.height - 29
                text: punkt.modelData.regen >= 10 ? punkt.modelData.regen + " %" : ""
                groesse: Optik.klein - 1
                color: Optik.akzent
            }
            Schrift {
                anchors.horizontalCenter: parent.horizontalCenter
                y: wurzel.height - 14
                text: punkt.index === 0 ? Sprache.t("Jetzt", "Now") : punkt.modelData.uhr + Sprache.t(" Uhr", ":00")
                leise: true
                groesse: Optik.klein - 1
            }
        }
    }
}
