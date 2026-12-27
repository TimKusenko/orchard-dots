import QtQuick
import qs.dienste
import qs.bausteine
import "werkzeug.js" as Werkzeug

// Zeichnen, Auswählen und Verschieben auf einer Fläche (PDF-Seite oder Bild). Kennt die Anmerkungen dieser Fläche
// (liste) und meldet Änderungen nach oben (neu, aendere, waehle); gespeichert wird woanders.
// werkzeug: auswahl, markieren, rechteck, ellipse, linie, pfeil, stift, text, notiz, unterschrift, unkenntlich
Item {
    id: wurzel

    property string werkzeug: "auswahl"
    property var liste: []
    property int gewaehlt: -1
    property var woerter: [] // Wörter der Seite (PDF), sonst leer
    property real skala: 1
    property color farbe: "#e5484d"
    property color markierFarbe: "#ffd84a"
    property real breite: 2
    property real schrift: 14
    property var unterschrift: null // { zuege, verhaeltnis }
    property string pixelBild: ""
    property bool aktiv: true
    // Textauswahl
    property int selVon: -1
    property int selBis: -1
    readonly property string auswahlText: selVon >= 0 ? Werkzeug.text(woerter, selVon, selBis) : ""
    property int bearbeitet: -1 // Text- oder Notiz-Anmerkung im Schreibfeld
    property var _entwurf: null
    signal neu(var an)
    signal aendere(int i, var an)
    signal entferne(int i)
    signal waehle(int i)
    signal fertigGeschrieben

    function _u(x) {
        return Math.max(0, Math.min(1, x / width));
    }
    function _v(y) {
        return Math.max(0, Math.min(1, y / height));
    }
    function auswahlWeg() {
        selVon = -1;
        selBis = -1;
    }
    function schreibe(i) {
        bearbeitet = i;
        feld.text = liste[i]?.text ?? "";
        feld.forceActiveFocus();
        feld.cursorPosition = feld.text.length;
    }
    function schreibenFertig() {
        if (bearbeitet < 0)
            return;
        const i = bearbeitet, a = liste[i];
        bearbeitet = -1;
        if (!a)
            return;
        if (feld.text.trim() === "" && a.art === "text")
            wurzel.entferne(i);
        else if (feld.text !== (a.text ?? "")) {
            const n = Werkzeug.kopie(a);
            n.text = feld.text;
            if (n.art === "text") {
                // Kasten wächst mit dem Text
                n.b = Math.max(n.b, Math.min(1 - n.x, (feldMass.advanceWidth + 12) / width));
                n.h = Math.max(0.02, (feld.contentHeight + 6) / height);
            }
            wurzel.aendere(i, n);
        }
        wurzel.fertigGeschrieben();
    }

    // Die Anmerkungen selbst
    Repeater {
        model: wurzel.liste
        Zeichen {
            required property var modelData
            required property int index
            an: modelData
            skala: wurzel.skala
            gewaehlt: wurzel.gewaehlt === index && wurzel.bearbeitet !== index
            pixelBild: wurzel.pixelBild
            visible: wurzel.bearbeitet !== index || modelData.art === "notiz"
        }
    }
    // Was gerade gezeichnet wird
    Zeichen {
        visible: wurzel._entwurf !== null
        an: wurzel._entwurf ?? ({})
        skala: wurzel.skala
        pixelBild: wurzel.pixelBild
    }
    // Ausgewählter Text
    Repeater {
        model: wurzel.selVon >= 0 ? Werkzeug.zeilen(wurzel.woerter, wurzel.selVon, wurzel.selBis) : []
        Rectangle {
            required property var modelData
            x: modelData[0] * wurzel.width
            y: modelData[1] * wurzel.height
            width: modelData[2] * wurzel.width
            height: modelData[3] * wurzel.height
            color: Qt.alpha(wurzel.werkzeug === "markieren" ? wurzel.markierFarbe : Optik.akzent, 0.35)
        }
    }
    // Griff zum Vergrößern der gewählten Anmerkung
    Rectangle {
        id: griff
        readonly property var a: wurzel.liste[wurzel.gewaehlt] ?? null
        readonly property bool linie: a && (a.art === "linie" || a.art === "pfeil")
        readonly property var k: a ? Werkzeug.kasten(a) : [0, 0, 0, 0]
        visible: wurzel.aktiv && wurzel.werkzeug === "auswahl" && Werkzeug.groessenbar(a) && wurzel.bearbeitet < 0
        width: 14
        height: 14
        radius: 7
        z: 5
        color: "white"
        border.width: 2
        border.color: Optik.akzent
        x: (linie ? a.x2 : k[0] + k[2]) * wurzel.width - 7
        y: (linie ? a.y2 : k[1] + k[3]) * wurzel.height - 7
    }

    MouseArea {
        id: maus
        anchors.fill: parent
        enabled: wurzel.aktiv
        acceptedButtons: Qt.LeftButton
        hoverEnabled: true
        cursorShape: wurzel.werkzeug === "auswahl" ? (wurzel.woerter.length > 0 ? Qt.IBeamCursor : Qt.ArrowCursor) : wurzel.werkzeug === "text" ? Qt.IBeamCursor : Qt.CrossCursor
        property point start
        property string tun: "" // ziehen, groesse, text, form, stift
        property int ziel: -1
        property var alt: null
        property int wortStart: -1
        onPressed: m => {
            wurzel.schreibenFertig();
            const u = wurzel._u(m.x), v = wurzel._v(m.y);
            start = Qt.point(u, v);
            tun = "";
            const tu = 6 / wurzel.width, tv = 6 / wurzel.height;
            if (wurzel.werkzeug === "auswahl") {
                if (griff.visible && Math.abs(m.x - griff.x - 7) < 12 && Math.abs(m.y - griff.y - 7) < 12) {
                    tun = "groesse";
                    ziel = wurzel.gewaehlt;
                    alt = wurzel.liste[ziel];
                    return;
                }
                for (let i = wurzel.liste.length - 1; i >= 0; i--)
                    if (Werkzeug.trifft(wurzel.liste[i], u, v, tu, tv)) {
                        tun = "ziehen";
                        ziel = i;
                        alt = wurzel.liste[i];
                        wurzel.auswahlWeg();
                        wurzel.waehle(i);
                        return;
                    }
                wurzel.waehle(-1);
            }
            if ((wurzel.werkzeug === "auswahl" || wurzel.werkzeug === "markieren") && wurzel.woerter.length > 0) {
                tun = "text";
                wortStart = Werkzeug.naechstes(wurzel.woerter, u, v);
                wurzel.selVon = -1;
                return;
            }
            wurzel.auswahlWeg();
            if (wurzel.werkzeug === "auswahl")
                return;
            if (wurzel.werkzeug === "stift") {
                tun = "stift";
                wurzel._entwurf = { art: "stift", farbe: String(wurzel.farbe), breite: wurzel.breite, zuege: [[[u, v]]] };
                return;
            }
            if (["rechteck", "ellipse", "unkenntlich", "markieren"].indexOf(wurzel.werkzeug) >= 0 || wurzel.werkzeug === "linie" || wurzel.werkzeug === "pfeil")
                tun = "form";
        }
        onPositionChanged: m => {
            if (!pressed)
                return;
            const u = wurzel._u(m.x), v = wurzel._v(m.y);
            if (tun === "ziehen")
                wurzel.aendere(ziel, Werkzeug.verschiebe(alt, u - start.x, v - start.y));
            else if (tun === "groesse")
                wurzel.aendere(ziel, Werkzeug.ziehe(alt, u, v));
            else if (tun === "text") {
                const i = Werkzeug.naechstes(wurzel.woerter, u, v);
                if (i >= 0 && wortStart >= 0 && (i !== wortStart || Math.abs(u - start.x) + Math.abs(v - start.y) > 0.004)) {
                    wurzel.selVon = wortStart;
                    wurzel.selBis = i;
                }
            } else if (tun === "stift") {
                const e = wurzel._entwurf;
                const z = e.zuege[0], l = z[z.length - 1];
                if (Math.abs(l[0] - u) * wurzel.width + Math.abs(l[1] - v) * wurzel.height > 2) {
                    wurzel._entwurf = Object.assign({}, e, { zuege: [z.concat([[u, v]])] });
                }
            } else if (tun === "form") {
                const w = wurzel.werkzeug, r = Werkzeug.rechteck(start.x, start.y, u, v);
                if (w === "linie" || w === "pfeil")
                    wurzel._entwurf = { art: w, farbe: String(wurzel.farbe), breite: wurzel.breite, x1: start.x, y1: start.y, x2: u, y2: v };
                else if (w === "markieren")
                    wurzel._entwurf = { art: "markierung", farbe: String(wurzel.markierFarbe), rechtecke: [r] };
                else
                    wurzel._entwurf = { art: w, farbe: String(wurzel.farbe), breite: wurzel.breite, x: r[0], y: r[1], b: r[2], h: r[3] };
            }
        }
        onReleased: m => {
            const u = wurzel._u(m.x), v = wurzel._v(m.y), w = wurzel.werkzeug;
            const e = wurzel._entwurf;
            wurzel._entwurf = null;
            if (tun === "text" && w === "markieren" && wurzel.selVon >= 0) {
                wurzel.neu({ art: "markierung", farbe: String(wurzel.markierFarbe), rechtecke: Werkzeug.zeilen(wurzel.woerter, wurzel.selVon, wurzel.selBis), text: wurzel.auswahlText });
                wurzel.auswahlWeg();
            } else if ((tun === "stift" || tun === "form") && e) {
                const k = Werkzeug.kasten(e);
                if (k[2] * wurzel.width + k[3] * wurzel.height > 6)
                    wurzel.neu(e);
            } else if (tun === "" && w === "text") {
                wurzel.neu({ art: "text", text: "", farbe: String(wurzel.farbe), schrift: wurzel.schrift, x: Math.min(u, 0.9), y: Math.min(v, 0.95), b: Math.min(0.35, 1 - Math.min(u, 0.9)), h: Math.max(0.02, wurzel.schrift * 1.5 * wurzel.skala / wurzel.height) });
                Qt.callLater(() => wurzel.schreibe(wurzel.liste.length - 1));
            } else if (tun === "" && w === "notiz") {
                const hb = 22 / wurzel.width, hh = 22 / wurzel.height;
                wurzel.neu({ art: "notiz", text: "", farbe: "#ffd84a", x: Math.min(u, 1 - hb), y: Math.min(v, 1 - hh), b: hb, h: hh });
                Qt.callLater(() => wurzel.schreibe(wurzel.liste.length - 1));
            } else if (tun === "" && w === "unterschrift" && wurzel.unterschrift) {
                const b = Math.min(0.32, 220 / wurzel.width), h = b * wurzel.width / wurzel.unterschrift.verhaeltnis / wurzel.height;
                wurzel.neu({ art: "unterschrift", farbe: String(wurzel.unterschrift.farbe ?? "#1a3a8a"), breite: 1.6, zuege: wurzel.unterschrift.zuege, x: Math.max(0, Math.min(1 - b, u - b / 2)), y: Math.max(0, Math.min(1 - h, v - h / 2)), b: b, h: h });
            }
            tun = "";
        }
        onDoubleClicked: m => {
            const u = wurzel._u(m.x), v = wurzel._v(m.y);
            for (let i = wurzel.liste.length - 1; i >= 0; i--) {
                const a = wurzel.liste[i];
                if ((a.art === "text" || a.art === "notiz") && Werkzeug.trifft(a, u, v, 0, 0)) {
                    wurzel.schreibe(i);
                    return;
                }
            }
            // Doppelklick auf ein Wort wählt es
            if (wurzel.woerter.length > 0) {
                const i = Werkzeug.naechstes(wurzel.woerter, u, v);
                wurzel.selVon = i;
                wurzel.selBis = i;
            }
        }
    }

    // Schreibfeld für Text und Notizen
    Rectangle {
        id: schreibKasten
        readonly property var a: wurzel.liste[wurzel.bearbeitet] ?? null
        readonly property bool notiz: a && a.art === "notiz"
        visible: wurzel.bearbeitet >= 0 && a !== null
        z: 10
        x: a ? (notiz ? Math.min(wurzel.width - width, a.x * wurzel.width + 28) : a.x * wurzel.width - 4) : 0
        y: a ? a.y * wurzel.height - 4 : 0
        width: notiz ? 240 : Math.max(120, (a ? a.b * wurzel.width : 0) + 8, feldMass.advanceWidth + 24)
        height: Math.max(notiz ? 90 : 0, feld.contentHeight + 10)
        radius: 6
        color: notiz ? "#fff6c4" : Qt.rgba(1, 1, 1, 0.92)
        border.width: 1.5
        border.color: Optik.akzent
        TextMetrics {
            id: feldMass
            font: feld.font
            text: feld.text.split("\n").reduce((a, b) => a.length > b.length ? a : b, "")
        }
        TextEdit {
            id: feld
            x: 4
            y: 4
            width: parent.width - 8
            wrapMode: TextEdit.Wrap
            color: schreibKasten.notiz ? "#3a2a00" : (schreibKasten.a?.farbe ?? "#000000")
            font.family: schreibKasten.notiz ? Optik.schrift : "Helvetica"
            font.pixelSize: schreibKasten.notiz ? 13 : Math.max(8, (schreibKasten.a?.schrift ?? 14) * wurzel.skala)
            selectByMouse: true
            Keys.onEscapePressed: wurzel.schreibenFertig()
            onActiveFocusChanged: if (!activeFocus && wurzel.bearbeitet >= 0)
                wurzel.schreibenFertig()
            Text {
                visible: feld.text === ""
                text: schreibKasten.notiz ? Sprache.t("Notiz …", "Note …") : Sprache.t("Text …", "Text …")
                color: Qt.alpha(feld.color, 0.45)
                font: feld.font
            }
        }
    }
}
