import QtQuick
import QtQuick.Shapes
import qs.dienste

// Runde Anzeige: ein Bogen von 0 bis 1, dahinter der leere Rest mit kleiner Lücke.
Item {
    id: wurzel

    property real wert: 0
    property real dicke: 8
    property real start: 135 // Grad, im Uhrzeigersinn ab rechts
    property real spanne: 270
    property color farbe: Optik.akzent
    property color grund: Optik.beruehrt
    property real gezeigt: 0
    // Nur das erste Füllen gleitet; danach springt jeder Messwert – sonst wäre die Fläche
    // bei Messungen alle 2 s ständig in Bewegung und zeichnete dauernd neu.
    property bool _erst: true
    onWertChanged: _zeige()
    Component.onCompleted: _zeige()
    function _zeige() {
        gezeigt = Math.max(0, Math.min(1, wert || 0));
        if (gezeigt > 0)
            Qt.callLater(() => wurzel._erst = false);
    }
    readonly property real halb: Math.max(1, Math.min(width, height) / 2 - dicke / 2)
    readonly property real luecke: spanne >= 360 && gezeigt <= 0 ? 0 : (dicke * 1.9) / halb * 180 / Math.PI

    Behavior on gezeigt {
        enabled: wurzel._erst
        NumberAnimation {
            duration: Bewegung.oeffnen
            easing.type: Easing.OutCubic
        }
    }
    Shape {
        anchors.fill: parent
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            readonly property real von: wurzel.spanne * wurzel.gezeigt + wurzel.luecke
            readonly property real rest: wurzel.spanne - von - (wurzel.spanne >= 360 ? wurzel.luecke : 0)
            strokeColor: rest > 0.5 ? wurzel.grund : "transparent"
            strokeWidth: wurzel.dicke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: wurzel.width / 2
                centerY: wurzel.height / 2
                radiusX: wurzel.halb
                radiusY: wurzel.halb
                startAngle: wurzel.start + wurzel.spanne * wurzel.gezeigt + wurzel.luecke
                sweepAngle: Math.max(0.5, wurzel.spanne * (1 - wurzel.gezeigt) - wurzel.luecke * (wurzel.spanne >= 360 ? 2 : 1))
            }
        }
        ShapePath {
            strokeColor: wurzel.spanne >= 360 && wurzel.gezeigt <= 0 ? "transparent" : wurzel.farbe
            strokeWidth: wurzel.dicke
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathAngleArc {
                centerX: wurzel.width / 2
                centerY: wurzel.height / 2
                radiusX: wurzel.halb
                radiusY: wurzel.halb
                startAngle: wurzel.start
                sweepAngle: Math.max(0.5, wurzel.spanne * wurzel.gezeigt)
            }
        }
    }
}
