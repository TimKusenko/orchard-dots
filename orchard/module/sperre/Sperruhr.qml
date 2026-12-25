import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Uhr von Sperre und Anmeldung. Stile: „gross“ eine Zeile, „gestapelt“ Stunden über Minuten, „klein“ ruhig,
// „analog“ ein Zifferblatt, „aus“ nur das Datum. Größe, Farbe, Schrift, Strichstärke und 12/24 h einstellbar.
Column {
    id: wurzel

    property real mass: 1
    property date jetzt: new Date()
    property bool links: false
    property bool rechts: false
    readonly property string stil: Einstellungen.wert("sperre.uhrStil", "gross")
    readonly property real faktor: Math.max(0.5, Math.min(1.6, Einstellungen.wert("anmeldung.uhrGroesse", 100) / 100))
    readonly property string schrift: Einstellungen.wert("anmeldung.uhrSchrift", "") || Optik.schriftKopf
    readonly property int gewicht: ({ duenn: Font.Light, normal: Font.Normal, halbfett: Font.DemiBold, fett: Font.Bold })[Einstellungen.wert("anmeldung.uhrGewicht", "halbfett")] ?? Font.DemiBold
    readonly property bool h24: Einstellungen.wert("anmeldung.uhr24", true)
    readonly property string farbArt: Einstellungen.wert("anmeldung.uhrFarbe", "weiss")
    readonly property color farbe: farbArt === "akzent" ? Qt.tint(Optik.akzent, "#40ffffff") : farbArt === "eigen" ? (Einstellungen.wert("anmeldung.uhrFarbeEigen", "#ffffff") || "#ffffff") : "#ffffff"
    readonly property string zeit: jetzt.toLocaleString(Sprache.gebiet, h24 ? "HH:mm" : "h:mm")
    readonly property real ausrichtung: links ? 0 : rechts ? 1 : 0.5

    spacing: stil === "gestapelt" ? 10 * mass : 0

    component Hell: Schrift {
        color: "#ffffff"
        x: (wurzel.width - width) * wurzel.ausrichtung
    }
    Hell {
        visible: Einstellungen.wert("anmeldung.datum", true) || wurzel.stil === "aus"
        text: wurzel.jetzt.toLocaleString(Sprache.gebiet, Sprache.deutsch ? "dddd, d. MMMM" : "dddd, d MMMM")
        groesse: Math.round((wurzel.stil === "klein" || wurzel.stil === "aus" ? 22 : 20) * wurzel.mass * Math.max(0.85, Math.min(1.25, wurzel.faktor)))
        font.weight: Font.Medium
        color: "#e6ffffff"
    }
    Item {
        visible: wurzel.stil === "analog"
        width: 1
        height: 14 * wurzel.mass
    }
    Hell {
        visible: wurzel.stil === "gross" || wurzel.stil === "klein"
        text: wurzel.zeit
        groesse: Math.round((wurzel.stil === "klein" ? 72 : 148) * wurzel.mass * wurzel.faktor)
        font.family: wurzel.schrift
        font.weight: wurzel.gewicht
        font.letterSpacing: (wurzel.stil === "klein" ? -2 : -6) * wurzel.mass * wurzel.faktor
        font.features: ({ tnum: 1 })
        lineHeight: 0.95
        color: wurzel.farbe
    }
    Repeater {
        model: wurzel.stil === "gestapelt" ? [wurzel.h24 ? "HH" : "hh", "mm"] : []
        Hell {
            required property string modelData
            required property int index
            text: wurzel.jetzt.toLocaleString(Sprache.gebiet, modelData)
            groesse: Math.round(158 * wurzel.mass * wurzel.faktor)
            height: 128 * wurzel.mass * wurzel.faktor
            font.family: wurzel.schrift
            font.weight: Math.min(Font.Black, wurzel.gewicht + 100)
            font.letterSpacing: -5 * wurzel.mass * wurzel.faktor
            font.features: ({ tnum: 1 })
            color: index === 0 ? wurzel.farbe : Qt.tint(Optik.akzent, "#73ffffff")
        }
    }
    // Zifferblatt: zeichnet nur einmal je Minute neu.
    Canvas {
        id: blatt
        visible: wurzel.stil === "analog"
        readonly property real d: Math.round(210 * wurzel.mass * wurzel.faktor)
        x: (wurzel.width - width) * wurzel.ausrichtung
        width: visible ? d : 0
        height: visible ? d : 0
        readonly property int minute: wurzel.jetzt.getHours() * 60 + wurzel.jetzt.getMinutes()
        onMinuteChanged: requestPaint()
        onDChanged: requestPaint()
        onVisibleChanged: if (visible)
            requestPaint()
        Connections {
            target: wurzel
            function onFarbeChanged() {
                blatt.requestPaint();
            }
        }
        onPaint: {
            const c = getContext("2d");
            const r = d / 2;
            c.reset();
            c.translate(r, r);
            c.fillStyle = Qt.rgba(1, 1, 1, 0.1);
            c.beginPath();
            c.arc(0, 0, r - 1, 0, Math.PI * 2);
            c.fill();
            c.strokeStyle = Qt.rgba(1, 1, 1, 0.3);
            c.lineWidth = 1.5;
            c.stroke();
            for (let i = 0; i < 60; i++) {
                const a = i / 60 * Math.PI * 2;
                const lang = i % 5 === 0;
                c.strokeStyle = Qt.rgba(1, 1, 1, lang ? 0.85 : 0.3);
                c.lineWidth = lang ? Math.max(2, r * 0.03) : 1;
                c.beginPath();
                c.moveTo(Math.sin(a) * r * (lang ? 0.8 : 0.86), -Math.cos(a) * r * (lang ? 0.8 : 0.86));
                c.lineTo(Math.sin(a) * r * 0.92, -Math.cos(a) * r * 0.92);
                c.stroke();
            }
            const h = (minute / 60) % 12, m = minute % 60;
            const zeiger = (winkel, laenge, breite, farbe) => {
                c.strokeStyle = farbe;
                c.lineWidth = breite;
                c.lineCap = "round";
                c.beginPath();
                c.moveTo(-Math.sin(winkel) * r * 0.1, Math.cos(winkel) * r * 0.1);
                c.lineTo(Math.sin(winkel) * r * laenge, -Math.cos(winkel) * r * laenge);
                c.stroke();
            };
            zeiger(h / 12 * Math.PI * 2, 0.5, Math.max(4, r * 0.07), wurzel.farbe);
            zeiger(m / 60 * Math.PI * 2, 0.74, Math.max(3, r * 0.045), wurzel.farbe);
            c.fillStyle = Optik.akzent;
            c.beginPath();
            c.arc(0, 0, Math.max(4, r * 0.05), 0, Math.PI * 2);
            c.fill();
        }
    }
}
