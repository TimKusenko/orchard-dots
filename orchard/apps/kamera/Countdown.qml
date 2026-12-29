import QtQuick
import QtQuick.Shapes
import qs.dienste
import qs.bausteine

// Selbstauslöser: großer Ring, der in der eingestellten Zeit gleichmäßig abläuft, die Sekunde springt in der Mitte
// kurz auf. Darunter „Abbrechen“. Nur sichtbar und nur animiert, solange der Countdown läuft.
Item {
    id: wurzel

    property int gesamt: 3 // Sekunden
    property int rest: 0
    readonly property bool laeuft: rest > 0
    property real _anteil: 1
    signal abbrechen

    visible: laeuft
    width: 172
    height: 172 + 54

    onLaeuftChanged: {
        if (laeuft) {
            _anteil = 1;
            ablauf.duration = gesamt * 1000;
            ablauf.restart();
        } else
            ablauf.stop();
    }
    onRestChanged: if (laeuft && Bewegung.flaechen)
        sprung.restart()

    NumberAnimation {
        id: ablauf
        target: wurzel
        property: "_anteil"
        from: 1
        to: 0
    }

    Rectangle {
        id: scheibe
        width: 172
        height: 172
        radius: 86
        color: Qt.rgba(0, 0, 0, 0.42)
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            component Bogen: ShapePath {
                id: bogen
                property real teil: 1
                fillColor: "transparent"
                strokeWidth: 6
                capStyle: ShapePath.RoundCap
                PathAngleArc {
                    centerX: 86
                    centerY: 86
                    radiusX: 78
                    radiusY: 78
                    startAngle: -90
                    sweepAngle: 360 * bogen.teil
                }
            }
            Bogen {
                strokeColor: Qt.rgba(1, 1, 1, 0.18)
            }
            Bogen {
                teil: wurzel._anteil
                strokeColor: wurzel._anteil > 0.001 ? "#ffffff" : "transparent"
            }
        }
        Schrift {
            id: zahl
            anchors.centerIn: parent
            text: wurzel.rest
            groesse: 84
            font.weight: Font.Bold
            font.features: { "tnum": 1 }
            color: "#ffffff"
        }
        SequentialAnimation {
            id: sprung
            NumberAnimation {
                target: zahl
                property: "scale"
                to: 1.18
                duration: 90
                easing.type: Easing.OutCubic
            }
            NumberAnimation {
                target: zahl
                property: "scale"
                to: 1
                duration: Bewegung.oeffnen
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.federnd
            }
        }
    }
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        width: abText.implicitWidth + 28
        height: 34
        radius: 17
        color: am.containsMouse ? Qt.rgba(1, 1, 1, 0.24) : Qt.rgba(0, 0, 0, 0.5)
        Accessible.role: Accessible.Button
        Accessible.name: abText.text
        Schrift {
            id: abText
            anchors.centerIn: parent
            text: Sprache.t("Abbrechen  ·  Esc", "Cancel  ·  Esc")
            font.weight: Font.DemiBold
            color: "#ffffff"
        }
        MouseArea {
            id: am
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: wurzel.abbrechen()
        }
    }
}
