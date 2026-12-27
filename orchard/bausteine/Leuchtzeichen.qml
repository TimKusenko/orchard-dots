import QtQuick
import QtQuick.Shapes
import qs.dienste

// Das leuchtende Orchard-Zeichen des Assistenten: Ring mit Blatt (wie Logo.qml), der Ring als Lichtband,
// in dem zwei Akzentfarben umlaufen, dahinter ein weicher Schein.
// aktiv: denkt oder hört gerade – das Licht läuft schneller und der Schein atmet. Ruhend steht alles still
// (keine Animation, kein Bildaufbau), sichtbar läuft es nur, solange das Zeichen zu sehen ist.
Item {
    id: wurzel

    property real groesse: 40
    property bool aktiv: false
    property bool hoert: false // beim Zuhören: der Schein folgt einem ruhigen Puls
    readonly property color farbe1: Optik.akzent
    readonly property color farbe2: Qt.hsla((farbe1.hslHue + 0.14) % 1, Math.min(1, farbe1.hslSaturation + 0.1), Math.min(0.75, farbe1.hslLightness + 0.12), 1)
    readonly property bool laeuft: visible && (aktiv || hoert) && Bewegung.stil !== "aus"
    property real winkel: 0
    property real atem: 0

    width: groesse
    height: groesse

    NumberAnimation on winkel {
        running: wurzel.laeuft
        from: 0
        to: 360
        duration: wurzel.hoert ? 2600 : 1500
        loops: Animation.Infinite
    }
    SequentialAnimation on atem {
        running: wurzel.laeuft
        loops: Animation.Infinite
        NumberAnimation {
            to: 1
            duration: wurzel.hoert ? 520 : 900
            easing.type: Easing.InOutSine
        }
        NumberAnimation {
            to: 0
            duration: wurzel.hoert ? 520 : 900
            easing.type: Easing.InOutSine
        }
    }
    onLaeuftChanged: if (!laeuft)
        atem = 0

    // Schein: ein weicher Kreis in der Akzentfarbe, nach außen durchsichtig.
    Shape {
        anchors.centerIn: parent
        width: wurzel.groesse * 1.7
        height: width
        opacity: 0.32 + 0.38 * wurzel.atem
        scale: 0.9 + 0.12 * wurzel.atem
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillGradient: RadialGradient {
                centerX: wurzel.groesse * 0.85
                centerY: wurzel.groesse * 0.85
                centerRadius: wurzel.groesse * 0.85
                focalX: centerX
                focalY: centerY
                GradientStop {
                    position: 0
                    color: Qt.alpha(wurzel.farbe1, 0.55)
                }
                GradientStop {
                    position: 0.55
                    color: Qt.alpha(wurzel.farbe2, 0.18)
                }
                GradientStop {
                    position: 1
                    color: Qt.alpha(wurzel.farbe2, 0)
                }
            }
            PathAngleArc {
                centerX: wurzel.groesse * 0.85
                centerY: wurzel.groesse * 0.85
                radiusX: wurzel.groesse * 0.85
                radiusY: wurzel.groesse * 0.85
                sweepAngle: 360
            }
        }
    }
    // Ring und Blatt im Feld 120 × 128 (wie das Logo), auf die Größe gebracht.
    Shape {
        anchors.centerIn: parent
        width: 120
        height: 128
        scale: wurzel.groesse / 128
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillRule: ShapePath.OddEvenFill
            fillGradient: ConicalGradient {
                centerX: 50
                centerY: 76
                angle: -wurzel.winkel
                GradientStop {
                    position: 0
                    color: wurzel.farbe1
                }
                GradientStop {
                    position: 0.5
                    color: wurzel.farbe2
                }
                GradientStop {
                    position: 1
                    color: wurzel.farbe1
                }
            }
            PathSvg {
                path: "M6 76a44 44 0 1 0 88 0a44 44 0 1 0 -88 0Z M22 76a28 28 0 1 1 56 0a28 28 0 1 1 -56 0Z"
            }
        }
        ShapePath {
            strokeColor: "transparent"
            fillGradient: LinearGradient {
                x1: 58
                y1: 40
                x2: 100
                y2: 8
                GradientStop {
                    position: 0
                    color: wurzel.farbe2
                }
                GradientStop {
                    position: 1
                    color: Qt.lighter(wurzel.farbe2, 1.25)
                }
            }
            PathSvg {
                path: "M58 40C58 20 74 8 100 8C100 32 84 44 58 40Z"
            }
        }
    }
}
