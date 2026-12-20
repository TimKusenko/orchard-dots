import QtQuick
import QtQuick.Shapes
import qs.dienste

// Das Orchard-Zeichen: ein Ring mit Blatt. Das Blatt trägt die Akzentfarbe.
// Maße wie docs/logo/logo-*.svg (Feld 120 × 128, Ring bei 58/76).
Item {
    id: wurzel
    property color farbe: Optik.text
    property color blatt: Optik.akzent
    property real groesse: 24
    width: groesse * 120 / 128
    height: groesse
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        transform: Scale {
            xScale: wurzel.height / 128
            yScale: wurzel.height / 128
        }
        ShapePath {
            strokeColor: wurzel.farbe
            strokeWidth: 16
            fillColor: "transparent"
            PathAngleArc {
                centerX: 50
                centerY: 76
                radiusX: 36
                radiusY: 36
                sweepAngle: 360
            }
        }
        ShapePath {
            strokeColor: "transparent"
            fillColor: wurzel.blatt
            PathSvg {
                path: "M58 40C58 20 74 8 100 8C100 32 84 44 58 40Z"
            }
        }
    }
}
