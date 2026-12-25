import QtQuick
import QtQuick.Shapes
import qs.dienste
import "wetterart.js" as WetterArt

// Selbst gezeichnete Wettersymbole: Sonne, Mond, Wolke, Regen, Schnee, Gewitter, Nebel.
// Gezeichnet auf einer Fläche von 100 × 100 und dann vergrößert – bleibt in jeder Größe scharf.
// code: WMO-Wettercode, tag: false = Nacht.
// phase (Sekunden, z. B. WetterHimmel.zeit): solange sie läuft, drehen Strahlen, treibt die Wolke, fallen Tropfen.
// Nur Lage und Deckkraft ändern sich – die Formen werden nicht neu berechnet.
Item {
    id: wurzel

    property int code: 0
    property bool tag: true
    property real groesse: 32
    property real phase: -1 // -1 = steht still
    readonly property bool bewegt: phase >= 0
    function _lauf(tempo, versatz) {
        return ((phase * tempo + versatz) % 1 + 1) % 1;
    }
    // klar, teils, wolke, nebel, niesel, regen, schnee, gewitter
    readonly property string art: WetterArt.art(code)
    readonly property bool faellt: art === "niesel" || art === "regen" || art === "schnee" || art === "gewitter"
    readonly property bool hell: !Optik.dunkel

    width: groesse
    height: groesse
    Accessible.role: Accessible.Graphic
    Accessible.name: Wetter.wort(code)

    // Farben der Symbole (fest, wie bei Wetterkarten üblich), im Hellen etwas kräftiger.
    readonly property color sonneA: "#ffd84d"
    readonly property color sonneB: "#ff9f2e"
    readonly property color mondA: hell ? "#d8cfa8" : "#f6f1dc"
    readonly property color mondB: hell ? "#b3a77a" : "#d8d0b4"
    readonly property color wolkeA: art === "gewitter" || art === "regen" ? (hell ? "#9aa6b6" : "#c9d1dc") : hell ? "#dde4ec" : "#ffffff"
    readonly property color wolkeB: art === "gewitter" || art === "regen" ? (hell ? "#6f7d90" : "#8e9aab") : hell ? "#a9b6c6" : "#cdd6e2"
    readonly property color tropfen: hell ? "#2f86e0" : "#5cb0ff"
    readonly property color flocke: hell ? "#7fb2e6" : "#e8f3ff"
    readonly property color blitz: "#ffc531"
    readonly property color nebel: hell ? "#8d98a6" : "#c3cbd6"

    Item {
        id: buehne
        width: 100
        height: 100
        scale: wurzel.groesse / 100
        transformOrigin: Item.TopLeft

        // Sonne: Scheibe mit acht Strahlen
        Shape {
            id: sonne
            visible: wurzel.tag && (wurzel.art === "klar" || wurzel.art === "teils")
            readonly property bool klein: wurzel.art !== "klar"
            width: 100
            height: 100
            scale: klein ? 0.6 : 1
            x: klein ? 18 : 0
            y: klein ? -13 : 0
            preferredRendererType: Shape.CurveRenderer
            Shape {
                width: 100
                height: 100
                rotation: wurzel.bewegt ? wurzel.phase * 9 % 45 : 0
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeColor: wurzel.sonneB
                    strokeWidth: 6.5
                    capStyle: ShapePath.RoundCap
                    fillColor: "transparent"
                    PathMultiline {
                        paths: {
                            const l = [];
                            for (let i = 0; i < 8; i++) {
                                const w = i * Math.PI / 4, s = Math.cos(w), c = Math.sin(w);
                                l.push([Qt.point(50 + 32 * s, 50 + 32 * c), Qt.point(50 + 42 * s, 50 + 42 * c)]);
                            }
                            return l;
                        }
                    }
                }
            }
            ShapePath {
                strokeColor: "transparent"
                fillGradient: LinearGradient {
                    x1: 30
                    y1: 28
                    x2: 70
                    y2: 74
                    GradientStop { position: 0; color: wurzel.sonneA }
                    GradientStop { position: 1; color: wurzel.sonneB }
                }
                PathAngleArc {
                    centerX: 50
                    centerY: 50
                    radiusX: 22
                    radiusY: 22
                    startAngle: 0
                    sweepAngle: 360
                }
            }
        }

        // Mond: Sichel aus zwei Kreisbögen
        Shape {
            visible: !wurzel.tag && (wurzel.art === "klar" || wurzel.art === "teils")
            readonly property bool klein: wurzel.art !== "klar"
            width: 100
            height: 100
            scale: klein ? 0.62 : 0.95
            x: klein ? 16 : 0
            y: klein ? -12 : 0
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: "transparent"
                fillGradient: LinearGradient {
                    x1: 25
                    y1: 25
                    x2: 70
                    y2: 80
                    GradientStop { position: 0; color: wurzel.mondA }
                    GradientStop { position: 1; color: wurzel.mondB }
                }
                startX: 44.15
                startY: 20.58
                PathArc {
                    x: 79.42
                    y: 55.85
                    radiusX: 30
                    radiusY: 30
                    useLargeArc: true
                    direction: PathArc.Counterclockwise
                }
                PathArc {
                    x: 44.15
                    y: 20.58
                    radiusX: 25
                    radiusY: 25
                    direction: PathArc.Clockwise
                }
            }
        }

        // Wolke: zwei Kreise auf einer runden Grundform, alle mit demselben Verlauf – wirkt wie ein Stück.
        Shape {
            id: wolke
            visible: wurzel.art !== "klar"
            readonly property bool vorn: wurzel.art === "teils"
            width: 100
            height: 60
            x: (vorn ? -4 : 0) + (wurzel.bewegt ? Math.sin(wurzel.phase * 0.7) * 3 : 0)
            y: vorn ? 32 : wurzel.faellt || wurzel.art === "nebel" ? 12 : 22
            scale: vorn ? 0.84 : 1
            transformOrigin: Item.BottomLeft
            preferredRendererType: Shape.CurveRenderer
            LinearGradient {
                id: wolkenVerlauf
                x1: 0
                y1: 6
                x2: 0
                y2: 58
                GradientStop { position: 0; color: wurzel.wolkeA }
                GradientStop { position: 1; color: wurzel.wolkeB }
            }
            ShapePath {
                strokeColor: "transparent"
                fillGradient: wolkenVerlauf
                PathAngleArc {
                    centerX: 56
                    centerY: 28
                    radiusX: 22
                    radiusY: 22
                    startAngle: 0
                    sweepAngle: 360
                }
            }
            ShapePath {
                strokeColor: "transparent"
                fillGradient: wolkenVerlauf
                PathAngleArc {
                    centerX: 32
                    centerY: 38
                    radiusX: 14
                    radiusY: 14
                    startAngle: 0
                    sweepAngle: 360
                }
            }
            ShapePath {
                strokeColor: "transparent"
                fillGradient: wolkenVerlauf
                PathRectangle {
                    x: 12
                    y: 32
                    width: 78
                    height: 26
                    radius: 13
                }
            }
        }

        // Regen (schräge Striche) und Niesel (kurze Tupfen)
        Shape {
            readonly property real lauf: wurzel.bewegt ? wurzel._lauf(1.3, 0) : 0
            visible: wurzel.art === "regen" || wurzel.art === "niesel" || wurzel.art === "gewitter"
            width: 100
            height: 100
            x: -lauf * 3
            y: lauf * 8
            opacity: wurzel.bewegt ? 1 - lauf * 0.8 : 1
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: wurzel.tropfen
                strokeWidth: wurzel.art === "niesel" ? 5 : 5.5
                capStyle: ShapePath.RoundCap
                fillColor: "transparent"
                PathMultiline {
                    readonly property real lang: wurzel.art === "niesel" ? 4 : 13
                    readonly property var spalten: wurzel.art === "gewitter" ? [32, 74] : [34, 53, 72]
                    paths: spalten.map(x => [Qt.point(x, 78), Qt.point(x - lang * 0.38, 78 + lang)])
                }
            }
        }

        // Schnee: kleine Flocken
        Repeater {
            model: wurzel.art === "schnee" ? [[33, 80], [53, 86], [73, 80], [43, 96], [63, 96]] : []
            Rectangle {
                required property var modelData
                required property int index
                readonly property real lauf: wurzel.bewegt ? wurzel._lauf(0.5, index * 0.37) : 0
                x: modelData[0] - 4.5 + (wurzel.bewegt ? Math.sin(wurzel.phase * 1.4 + index) * 2 : 0)
                y: modelData[1] - 6 + lauf * 7
                opacity: wurzel.bewegt ? Math.min(1, (1 - lauf) * 2) : 1
                width: 9
                height: 9
                radius: 4.5
                color: wurzel.flocke
            }
        }

        // Gewitter: Blitz
        Shape {
            visible: wurzel.art === "gewitter"
            anchors.fill: parent
            opacity: wurzel.bewegt && wurzel._lauf(0.3, 0) > 0.93 ? 0.25 : 1
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: wurzel.blitz
                strokeWidth: 2
                joinStyle: ShapePath.RoundJoin
                fillColor: wurzel.blitz
                startX: 57
                startY: 64
                PathLine { x: 44; y: 83 }
                PathLine { x: 53; y: 83 }
                PathLine { x: 47; y: 99 }
                PathLine { x: 64; y: 77 }
                PathLine { x: 55; y: 77 }
                PathLine { x: 61; y: 64 }
                PathLine { x: 57; y: 64 }
            }
        }

        // Nebel: zwei Streifen unter der Wolke
        Shape {
            visible: wurzel.art === "nebel"
            width: 100
            height: 100
            x: wurzel.bewegt ? Math.sin(wurzel.phase * 0.5) * 5 : 0
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: wurzel.nebel
                strokeWidth: 6
                capStyle: ShapePath.RoundCap
                fillColor: "transparent"
                PathMultiline {
                    paths: [[Qt.point(18, 82), Qt.point(70, 82)], [Qt.point(32, 94), Qt.point(84, 94)]]
                }
            }
        }
    }
}
