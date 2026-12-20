import QtQuick
import QtQuick.Shapes
import qs.dienste

// Anzeige als Ring. Was hineingehört, steht als Kind darin.
Item {
    id: ring

    property real wert: 0
    property real staerke: 2.5
    property color farbe: Optik.akzent
    property color spur: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.12)
    readonly property real _r: Math.max(1, (Math.min(width, height) - staerke) / 2)

    component Bogen: ShapePath {
        id: bogen
        property real winkel: 360
        strokeWidth: ring.staerke
        fillColor: "transparent"
        capStyle: ShapePath.RoundCap
        PathAngleArc {
            centerX: ring.width / 2
            centerY: ring.height / 2
            radiusX: ring._r
            radiusY: ring._r
            startAngle: -90
            sweepAngle: bogen.winkel
        }
    }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        Bogen {
            strokeColor: ring.spur
        }
        Bogen {
            strokeColor: ring.wert > 0.004 ? ring.farbe : "transparent"
            winkel: 360 * Math.max(0.01, Math.min(1, ring.wert))
        }
    }
}
