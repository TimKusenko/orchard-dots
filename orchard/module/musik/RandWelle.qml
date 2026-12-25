import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.dienste

// Lichtband am unteren Bildschirmrand, das im Takt der Musik atmet (Bass in der Mitte, Höhen außen).
// Wird nur geladen, solange Musik spielt und bewegung.musikWelle an ist (shell.qml). Klicks gehen durch.
// Sparsam: höchstens 15 Bilder je Sekunde, 32 einfache Flächen, kein Shader.
Variants {
    model: Quickshell.screens

    PanelWindow {
        id: fenster

        required property var modelData
        readonly property int hoehe: 64
        readonly property int anzahl: 32
        property var w: new Array(32).fill(0)
        property bool da: false

        screen: modelData
        anchors {
            bottom: true
            left: true
            right: true
        }
        implicitHeight: hoehe
        exclusionMode: ExclusionMode.Ignore
        exclusiveZone: 0
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "orchard-musikwelle"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        color: "transparent"
        mask: Region {}

        Component.onCompleted: {
            Spektrum.zuschauer++;
            da = true;
        }
        Component.onDestruction: Spektrum.zuschauer--

        Timer {
            interval: 66
            repeat: true
            running: true
            onTriggered: fenster.w = Spektrum.werte
        }

        Item {
            id: band
            anchors.fill: parent
            opacity: fenster.da ? 1 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: Bewegung.oeffnen * 2
                }
            }

            // Grundlicht: eine dünne, leuchtende Linie über die ganze Breite
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 3
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop {
                        position: 0
                        color: "transparent"
                    }
                    GradientStop {
                        position: 0.5
                        color: Qt.alpha(Optik.akzent, 0.55)
                    }
                    GradientStop {
                        position: 1
                        color: "transparent"
                    }
                }
            }
            Row {
                anchors.bottom: parent.bottom
                width: parent.width
                Repeater {
                    model: fenster.anzahl
                    Rectangle {
                        required property int index
                        // gespiegelt: Bass in der Mitte, Höhen nach außen
                        readonly property int quelle: Math.min(31, Math.floor(Math.abs(index - (fenster.anzahl - 1) / 2) / ((fenster.anzahl - 1) / 2) * 31))
                        readonly property real v: fenster.w[quelle] ?? 0
                        readonly property real rand: Math.sin(Math.PI * (index + 0.5) / fenster.anzahl) // an den Seiten leiser
                        anchors.bottom: parent.bottom
                        width: band.width / fenster.anzahl
                        height: 3 + v * (fenster.hoehe - 6) * (0.45 + 0.55 * rand)
                        gradient: Gradient {
                            GradientStop {
                                position: 0
                                color: "transparent"
                            }
                            GradientStop {
                                position: 1
                                color: Qt.alpha(Optik.akzent, 0.18 + 0.32 * rand)
                            }
                        }
                    }
                }
            }
        }
    }
}
