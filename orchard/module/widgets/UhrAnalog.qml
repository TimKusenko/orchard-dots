import QtQuick
import QtQuick.Shapes
import Quickshell
import qs.dienste
import qs.bausteine

// Zeigeruhr: weich gewelltes Zifferblatt, dicke runde Zeiger, das Datum klein darunter. Rückt einmal in der Minute weiter.
Item {
    id: wurzel

    implicitWidth: 210
    implicitHeight: 210

    SystemClock {
        id: uhr
        precision: SystemClock.Minutes
    }
    readonly property real minuten: uhr.date.getMinutes()
    readonly property real stunden: uhr.date.getHours() % 12 + minuten / 60

    // Zwölf flache Wellen, eine je Stunde.
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeWidth: 1.5
            strokeColor: Optik.dunkel ? "#38ffffff" : "#b3ffffff"
            fillColor: Qt.alpha(Optik.grund, Math.max(0.6, Optik.deckung))
            PathPolyline {
                path: {
                    const p = [], r = wurzel.width / 2;
                    for (let i = 0; i <= 240; i++) {
                        const w = i / 240 * 2 * Math.PI, a = r * (0.945 + 0.035 * Math.cos(12 * w));
                        p.push(Qt.point(r + a * Math.sin(w), r - a * Math.cos(w)));
                    }
                    return p;
                }
            }
        }
    }
    Schrift {
        // Das Datum steht unten, oben, links oder rechts: dort, wo gerade kein Zeiger ist.
        readonly property real seite: {
            const fern = (a, b) => Math.abs((a - b + 540) % 360 - 180) > 42;
            return [180, 0, 270, 90].find(w => fern(w, wurzel.stunden * 30) && fern(w, wurzel.minuten * 6)) ?? 180;
        }
        x: (parent.width - width) / 2 + Math.sin(seite * Math.PI / 180) * parent.width * 0.27
        y: (parent.height - height) / 2 - Math.cos(seite * Math.PI / 180) * parent.height * 0.25
        text: uhr.date.toLocaleString(Sprache.gebiet, Sprache.deutsch ? "ddd d." : "ddd d")
        groesse: 13
        font.weight: Font.DemiBold
        leise: true
    }
    component Zeiger: Rectangle {
        id: zeiger
        property real winkel: 0
        x: wurzel.width / 2 - width / 2
        y: wurzel.height / 2 - height + width / 2
        radius: width / 2
        antialiasing: true
        transform: Rotation {
            origin.x: zeiger.width / 2
            origin.y: zeiger.height - zeiger.width / 2
            angle: zeiger.winkel
        }
    }
    Zeiger {
        width: 15
        height: 62
        color: Optik.text
        winkel: wurzel.stunden * 30
    }
    Zeiger {
        width: 11
        height: 84
        color: Optik.akzent
        winkel: wurzel.minuten * 6
    }
    Rectangle {
        anchors.centerIn: parent
        width: 7
        height: 7
        radius: 3.5
        color: Optik.aufAkzent
    }
}
