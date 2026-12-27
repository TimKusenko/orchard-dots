import QtQuick
import qs.dienste
import qs.bausteine
import "werkzeug.js" as Werkzeug

// Zeichnet eine Anmerkung über einer Seite oder einem Bild. Lagen sind Anteile (0…1) der Fläche (parent),
// Strichstärke und Schriftgröße in pt; skala = Pixel je pt. Arten: markierung, rechteck, ellipse, linie, pfeil,
// stift, unterschrift, text, notiz, unkenntlich (braucht pixelBild: verpixelte Kopie desselben Bildes).
Item {
    id: wurzel

    property var an: ({})
    property real skala: 1
    property bool gewaehlt: false
    property string pixelBild: ""
    readonly property string art: an.art ?? ""
    readonly property real fb: parent ? parent.width : 0
    readonly property real fh: parent ? parent.height : 0
    readonly property var kasten: Werkzeug.kasten(an)
    readonly property color farbe: an.farbe ?? "#e5484d"
    readonly property real strich: Math.max(1, (an.breite ?? 2) * skala)

    x: kasten[0] * fb
    y: kasten[1] * fh
    width: Math.max(1, kasten[2] * fb)
    height: Math.max(1, kasten[3] * fh)

    // Markierung: halbdurchsichtige Felder über dem Text
    Repeater {
        model: wurzel.art === "markierung" ? (wurzel.an.rechtecke ?? []) : []
        Rectangle {
            required property var modelData
            x: (modelData[0] - wurzel.kasten[0]) * wurzel.fb
            y: (modelData[1] - wurzel.kasten[1]) * wurzel.fh
            width: modelData[2] * wurzel.fb
            height: modelData[3] * wurzel.fh
            radius: 2
            color: Qt.alpha(wurzel.farbe, 0.42)
        }
    }
    Rectangle {
        visible: wurzel.art === "rechteck" || wurzel.art === "ellipse"
        anchors.fill: parent
        color: "transparent"
        radius: wurzel.art === "ellipse" ? Math.min(width, height) / 2 : 2
        border.width: wurzel.strich
        border.color: wurzel.farbe
        // Ellipsen, die keine Kreise sind, zeichnet die Leinwand
        opacity: wurzel.art === "ellipse" && Math.abs(width - height) > 2 ? 0 : 1
    }
    Canvas {
        id: leinwand
        readonly property bool noetig: ["linie", "pfeil", "stift", "unterschrift"].indexOf(wurzel.art) >= 0 || wurzel.art === "ellipse" && Math.abs(wurzel.width - wurzel.height) > 2
        visible: noetig
        anchors.fill: parent
        anchors.margins: -wurzel.strich * 4
        renderStrategy: Canvas.Cooperative
        onWidthChanged: requestPaint()
        onHeightChanged: requestPaint()
        onPaint: {
            const c = getContext("2d");
            c.reset();
            if (!noetig)
                return;
            const r = wurzel.strich * 4, a = wurzel.an, fb = wurzel.fb, fh = wurzel.fh, k = wurzel.kasten;
            const px = u => (u - k[0]) * fb + r, py = v => (v - k[1]) * fh + r;
            c.strokeStyle = wurzel.farbe;
            c.lineWidth = wurzel.strich;
            c.lineCap = "round";
            c.lineJoin = "round";
            c.beginPath();
            if (wurzel.art === "ellipse") {
                c.ellipse(r, r, wurzel.width, wurzel.height);
            } else if (wurzel.art === "linie" || wurzel.art === "pfeil") {
                const x1 = px(a.x1), y1 = py(a.y1), x2 = px(a.x2), y2 = py(a.y2);
                c.moveTo(x1, y1);
                c.lineTo(x2, y2);
                if (wurzel.art === "pfeil") {
                    const w = Math.atan2(y2 - y1, x2 - x1), l = Math.max(10, wurzel.strich * 4.5);
                    c.moveTo(x2 - l * Math.cos(w - 0.45), y2 - l * Math.sin(w - 0.45));
                    c.lineTo(x2, y2);
                    c.lineTo(x2 - l * Math.cos(w + 0.45), y2 - l * Math.sin(w + 0.45));
                }
            } else {
                // stift: Lagen auf der Fläche; unterschrift: Lagen im eigenen Kasten
                const innen = wurzel.art === "unterschrift";
                for (const zug of a.zuege ?? []) {
                    for (let i = 0; i < zug.length; i++) {
                        const x = innen ? zug[i][0] * wurzel.width + r : px(zug[i][0]), y = innen ? zug[i][1] * wurzel.height + r : py(zug[i][1]);
                        if (i === 0)
                            c.moveTo(x, y);
                        else
                            c.lineTo(x, y);
                    }
                }
            }
            c.stroke();
        }
        Connections {
            target: wurzel
            function onAnChanged() {
                leinwand.requestPaint();
            }
            function onSkalaChanged() {
                leinwand.requestPaint();
            }
        }
    }
    Text {
        visible: wurzel.art === "text"
        anchors.fill: parent
        text: wurzel.an.text ?? ""
        color: wurzel.farbe
        font.family: "Helvetica"
        font.pixelSize: Math.max(4, (wurzel.an.schrift ?? 14) * wurzel.skala)
        wrapMode: Text.Wrap
        lineHeight: 1.1
    }
    // Notiz: kleines Zettelchen, der Text steht beim Überfahren daneben
    Rectangle {
        visible: wurzel.art === "notiz"
        anchors.fill: parent
        radius: 5
        color: wurzel.farbe
        border.width: 1
        border.color: Qt.darker(wurzel.farbe, 1.3)
        Symbol {
            anchors.centerIn: parent
            name: "sticky_note_2"
            groesse: parent.height * 0.62
            color: "#3a2a00"
        }
        HoverHandler {
            id: notizMaus
        }
        Rectangle {
            visible: notizMaus.hovered && (wurzel.an.text ?? "") !== ""
            x: parent.width + 6
            width: Math.min(260, notizText.implicitWidth + 20)
            height: notizText.implicitHeight + 14
            radius: 8
            color: "#fff6c4"
            border.width: 1
            border.color: "#e2c95a"
            Text {
                id: notizText
                x: 10
                y: 7
                width: 240
                text: wurzel.an.text ?? ""
                wrapMode: Text.Wrap
                color: "#3a2a00"
                font.pixelSize: 13
            }
        }
    }
    // Unkenntlich: derselbe Ausschnitt aus dem verpixelten Bild
    Item {
        visible: wurzel.art === "unkenntlich"
        anchors.fill: parent
        clip: true
        Image {
            x: -wurzel.x
            y: -wurzel.y
            width: wurzel.fb
            height: wurzel.fh
            source: wurzel.pixelBild !== "" && wurzel.art === "unkenntlich" ? "file://" + wurzel.pixelBild : ""
            smooth: false
            asynchronous: true
        }
        Rectangle {
            anchors.fill: parent
            visible: wurzel.pixelBild === ""
            color: "#202226"
        }
    }
    // Auswahl
    Rectangle {
        visible: wurzel.gewaehlt
        anchors.fill: parent
        anchors.margins: -5
        color: "transparent"
        radius: 4
        border.width: 1.5
        border.color: Optik.akzent
    }
}
