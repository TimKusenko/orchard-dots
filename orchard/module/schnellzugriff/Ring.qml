import QtQuick
import QtQuick.Shapes
import qs.dienste

// Fortschrittsring. Was hineingelegt wird, steht in der Mitte.
Item {
    id: wurzel

    property real wert: 0
    property real dicke: 8
    property color farbe: Optik.akzent
    default property alias inhalt: mitte.data
    readonly property real _wert: Math.max(0, Math.min(1, wert))

    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        component Bogen: ShapePath {
            id: bogen
            property real teil: 1
            fillColor: "transparent"
            strokeWidth: wurzel.dicke
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: wurzel.width / 2
                centerY: wurzel.height / 2
                radiusX: (wurzel.width - wurzel.dicke) / 2
                radiusY: (wurzel.height - wurzel.dicke) / 2
                startAngle: -90
                sweepAngle: 360 * bogen.teil
            }
        }
        Bogen {
            strokeColor: Optik.beruehrt
        }
        Bogen {
            teil: wurzel._wert
            strokeColor: wurzel._wert > 0 ? wurzel.farbe : "transparent"
        }
    }
    Item {
        id: mitte
        anchors.fill: parent
    }
}
