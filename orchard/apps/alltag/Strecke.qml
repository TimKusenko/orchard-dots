import QtQuick
import qs.dienste
import qs.bausteine

// Strecke eines Trainings als Linienzeichnung ohne Kartendienst: Punkte x/y 0…1 (Norden oben), Start grün, Ziel als Ring.
// profil: Höhen in Metern → kleines Höhenprofil darunter (leer: keins).
Item {
    id: wurzel

    property var strecke: null // {punkte: [[x, y]…], breite, hoehe}
    property var profil: []
    property color farbe: "#13a07f"
    readonly property real profilHoehe: profil.length > 1 ? 54 : 0
    implicitHeight: 260 + profilHoehe

    Rectangle {
        id: flaeche
        width: parent.width
        height: parent.height - wurzel.profilHoehe - (wurzel.profilHoehe > 0 ? 8 : 0)
        radius: Optik.rundung * 0.6
        color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.03) : Qt.rgba(0, 0, 0, 0.025)
        border.width: 1
        border.color: Optik.kartenLinie
        Canvas {
            id: zeichnung
            anchors.fill: parent
            anchors.margins: 18
            renderStrategy: Canvas.Cooperative
            onPaint: {
                const c = getContext("2d");
                c.reset();
                const s = wurzel.strecke;
                if (!s || !s.punkte || s.punkte.length < 2)
                    return;
                const m = Math.min(width / s.breite, height / s.hoehe);
                const ox = (width - s.breite * m) / 2, oy = (height - s.hoehe * m) / 2;
                const px = p => ox + p[0] * m, py = p => oy + p[1] * m;
                c.lineJoin = "round";
                c.lineCap = "round";
                // Schatten-Linie, dann die Strecke
                c.strokeStyle = Qt.alpha(wurzel.farbe, 0.18);
                c.lineWidth = 9;
                c.beginPath();
                c.moveTo(px(s.punkte[0]), py(s.punkte[0]));
                for (let i = 1; i < s.punkte.length; i++)
                    c.lineTo(px(s.punkte[i]), py(s.punkte[i]));
                c.stroke();
                c.strokeStyle = wurzel.farbe;
                c.lineWidth = 3.5;
                c.stroke();
                const a = s.punkte[0], z = s.punkte[s.punkte.length - 1];
                c.fillStyle = Optik.dunkel ? "#1c1c1e" : "#ffffff";
                c.strokeStyle = wurzel.farbe;
                c.lineWidth = 3;
                c.beginPath();
                c.arc(px(z), py(z), 7, 0, Math.PI * 2);
                c.fill();
                c.stroke();
                c.fillStyle = "#22c55e";
                c.beginPath();
                c.arc(px(a), py(a), 6, 0, Math.PI * 2);
                c.fill();
            }
        }
        Symbol {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 10
            name: "navigation"
            groesse: 16
            color: Optik.leise
            Accessible.name: Sprache.t("Norden oben", "North up")
        }
    }
    Canvas {
        id: hoehen
        visible: wurzel.profilHoehe > 0
        y: flaeche.height + 8
        width: parent.width
        height: wurzel.profilHoehe
        renderStrategy: Canvas.Cooperative
        onPaint: {
            const c = getContext("2d");
            c.reset();
            const h = wurzel.profil;
            if (h.length < 2)
                return;
            const lo = Math.min(...h), hi = Math.max(...h), span = Math.max(10, hi - lo);
            const x = i => i / (h.length - 1) * width, y = v => height - 4 - (v - lo) / span * (height - 12);
            c.beginPath();
            c.moveTo(0, height);
            for (let i = 0; i < h.length; i++)
                c.lineTo(x(i), y(h[i]));
            c.lineTo(width, height);
            c.closePath();
            c.fillStyle = Qt.alpha(wurzel.farbe, 0.16);
            c.fill();
            c.beginPath();
            for (let i = 0; i < h.length; i++)
                i ? c.lineTo(x(i), y(h[i])) : c.moveTo(x(i), y(h[i]));
            c.strokeStyle = Qt.alpha(wurzel.farbe, 0.8);
            c.lineWidth = 1.5;
            c.stroke();
        }
        Schrift {
            anchors.right: parent.right
            anchors.top: parent.top
            text: wurzel.profil.length > 1 ? Math.round(Math.min(...wurzel.profil)) + "–" + Math.round(Math.max(...wurzel.profil)) + " m" : ""
            leise: true
            groesse: Optik.klein - 1
        }
    }
    onStreckeChanged: zeichnung.requestPaint()
    onProfilChanged: hoehen.requestPaint()
    onWidthChanged: {
        zeichnung.requestPaint();
        hoehen.requestPaint();
    }
    Connections {
        target: Optik
        function onDunkelChanged() {
            zeichnung.requestPaint();
        }
    }
}
