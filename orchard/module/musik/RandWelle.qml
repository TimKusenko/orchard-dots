import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.dienste

// Fließende Wellen am Bildschirmrand, die mit der Musik anschwellen (Bass in der Mitte, Höhen außen);
// ohne Ton wogen sie leise. Stil „Lichtband“: ein ruhiges Leuchten ohne Kurven.
// Wird nur geladen, solange Musik spielt und bewegung.musikWelle an ist (shell.qml). Klicks gehen durch.
// Sparsam für alte Rechner: ein einziger Shader-Durchgang je Rand, höchstens 25 Bilder je Sekunde,
// das Spektrum auf 8 Bänder verdichtet. Ohne Grafikkarte (Software-Darstellung): nur ein stilles Leuchten.
Scope {
    id: wurzel

    readonly property string ort: Einstellungen.wert("bewegung.musikWelleOrt", "unten") // unten | seiten | rundum
    readonly property string stil: Einstellungen.wert("bewegung.musikWelleStil", "wellen") // wellen | lichtband
    readonly property int hoehe: Math.max(24, Math.min(200, Einstellungen.wert("bewegung.musikWelleHoehe", 72)))
    readonly property real staerke: Math.max(0.1, Math.min(1, Einstellungen.wert("bewegung.musikWelleStaerke", 70) / 100))
    readonly property bool mitGpu: GraphicsInfo.api !== GraphicsInfo.Software
    // Akzent und zwei Nachbartöne: dieselbe Familie, leicht verschoben
    readonly property color farbeA: Optik.akzent
    readonly property color farbeB: Qt.hsla((Optik.akzent.hslHue + 0.07) % 1, Math.min(1, Optik.akzent.hslSaturation * 0.9 + 0.05), Math.min(0.78, Optik.akzent.hslLightness + 0.1), 1)
    readonly property color farbeC: Qt.hsla((Optik.akzent.hslHue + 0.93) % 1, Math.min(1, Optik.akzent.hslSaturation * 0.85 + 0.05), Math.max(0.35, Optik.akzent.hslLightness - 0.04), 1)

    // Geglättete Bänder (0…1) und die Zeit: einmal für alle Ränder gerechnet
    property vector4d b0: Qt.vector4d(0, 0, 0, 0)
    property vector4d b1: Qt.vector4d(0, 0, 0, 0)
    property real zeit: Math.random() * 100
    property real _letzt: 0

    Component.onCompleted: Spektrum.zuschauer++
    Component.onDestruction: Spektrum.zuschauer--

    Timer {
        interval: 40 // 25 Bilder je Sekunde
        repeat: true
        running: true
        onTriggered: {
            const jetzt = Date.now();
            wurzel.zeit += wurzel._letzt > 0 ? Math.min(0.1, (jetzt - wurzel._letzt) / 1000) : 0.04;
            wurzel._letzt = jetzt;
            const w = Spektrum.werte, z = [];
            for (let i = 0; i < 8; i++)
                z.push(((w[i * 4] ?? 0) + (w[i * 4 + 1] ?? 0) + (w[i * 4 + 2] ?? 0) + (w[i * 4 + 3] ?? 0)) / 4);
            // Anschwellen schnell, Abschwellen langsam: wirkt weich, nicht zappelig
            const a = [wurzel.b0.x, wurzel.b0.y, wurzel.b0.z, wurzel.b0.w, wurzel.b1.x, wurzel.b1.y, wurzel.b1.z, wurzel.b1.w];
            for (let i = 0; i < 8; i++)
                a[i] += (z[i] - a[i]) * (z[i] > a[i] ? 0.45 : 0.12);
            wurzel.b0 = Qt.vector4d(a[0], a[1], a[2], a[3]);
            wurzel.b1 = Qt.vector4d(a[4], a[5], a[6], a[7]);
        }
    }

    component Rand: PanelWindow {
        id: fenster

        required property var modelData
        property int seite: 0 // 0 unten, 1 links, 2 rechts
        property bool da: false

        screen: modelData
        anchors {
            bottom: true
            top: seite !== 0
            left: seite !== 2
            right: seite !== 1
        }
        implicitHeight: seite === 0 ? wurzel.hoehe : 0
        implicitWidth: seite === 0 ? 0 : Math.round(wurzel.hoehe * 0.75)
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "orchard-musikwelle"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        color: "transparent"
        mask: Region {}

        Component.onCompleted: da = true

        Item {
            anchors.fill: parent
            opacity: fenster.da ? 1 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: Bewegung.oeffnen * 2
                }
            }
            ShaderEffect {
                anchors.fill: parent
                visible: wurzel.mitGpu
                fragmentShader: Qt.resolvedUrl("randwelle.frag.qsb")
                property color farbeA: wurzel.farbeA
                property color farbeB: wurzel.farbeB
                property color farbeC: wurzel.farbeC
                property vector4d baender0: wurzel.b0
                property vector4d baender1: wurzel.b1
                property size groesse: Qt.size(width, height)
                property real zeit: wurzel.zeit
                property real seite: fenster.seite
                property real stil: wurzel.stil === "lichtband" ? 1 : 0
                property real staerke: wurzel.staerke
            }
            // Ohne Grafikkarte: ein stilles, sanft atmendes Leuchten (kein Bild je Takt nötig)
            Rectangle {
                visible: !wurzel.mitGpu
                anchors.fill: parent
                opacity: 0.35 + 0.4 * wurzel.staerke * wurzel.b0.x
                gradient: Gradient {
                    orientation: fenster.seite === 0 ? Gradient.Vertical : Gradient.Horizontal
                    GradientStop {
                        position: 0
                        color: fenster.seite === 1 ? Qt.alpha(wurzel.farbeA, 0.4) : "transparent"
                    }
                    GradientStop {
                        position: 1
                        color: fenster.seite === 1 ? "transparent" : Qt.alpha(wurzel.farbeA, 0.4)
                    }
                }
            }
        }
    }

    Variants {
        model: wurzel.ort !== "seiten" ? Quickshell.screens : []
        Rand {
            seite: 0
        }
    }
    Variants {
        model: wurzel.ort !== "unten" ? Quickshell.screens : []
        Rand {
            seite: 1
        }
    }
    Variants {
        model: wurzel.ort !== "unten" ? Quickshell.screens : []
        Rand {
            seite: 2
        }
    }
}
