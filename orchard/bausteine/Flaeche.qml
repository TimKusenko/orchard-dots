import QtQuick
import qs.dienste

// Grundfläche jedes Panels in der gewählten Optik-Stufe.
// ortX/ortY: Lage dieser Fläche auf dem Bildschirm, damit das Glas den richtigen Bildausschnitt zeigt.
Item {
    id: wurzel

    property real radius: Optik.rundung
    property real ortX: 0
    property real ortY: 0
    property real schirmB: 1920
    property real schirmH: 1080
    property real deckung: Optik.deckung
    readonly property bool mitGlas: Optik.glas && GraphicsInfo.api !== GraphicsInfo.Software

    Loader {
        anchors.fill: parent
        active: !wurzel.mitGlas
        sourceComponent: Rectangle {
            radius: wurzel.radius
            color: Qt.alpha(Optik.grund, Optik.glas ? 0.9 : wurzel.deckung)
            border.width: 1
            border.color: Optik.linie
        }
    }

    Loader {
        anchors.fill: parent
        active: wurzel.mitGlas
        sourceComponent: Item {
            // Kleines Bild, groß gezogen: so ist es weichgezeichnet, ohne dass ein Filter rechnet.
            Image {
                id: klein
                visible: false
                width: 64
                height: 36
                source: Bild.quelle
                sourceSize: Qt.size(64, 36)
                fillMode: Image.PreserveAspectCrop
                smooth: true
                asynchronous: true
            }
            Rectangle {
                anchors.fill: parent
                radius: wurzel.radius
                color: Qt.alpha(Optik.grund, 0.9)
                visible: klein.status !== Image.Ready
            }
            ShaderEffectSource {
                id: quelle
                sourceItem: klein
                live: false
                smooth: true
                textureSize: Qt.size(64, 36)
                visible: false
            }
            Connections {
                target: klein
                function onStatusChanged() {
                    if (klein.status === Image.Ready)
                        quelle.scheduleUpdate();
                }
            }
            ShaderEffect {
                anchors.fill: parent
                visible: klein.status === Image.Ready
                fragmentShader: Qt.resolvedUrl("../shader/glas.frag.qsb")
                property var bild: quelle
                property real radius: wurzel.radius
                property real randBreite: Math.min(26, height * 0.45)
                property real brechung: Math.min(60, height * 0.9)
                property size groesse: Qt.size(width, height)
                property point ort: Qt.point(wurzel.ortX, wurzel.ortY)
                property size schirm: Qt.size(Math.max(1, wurzel.schirmB), Math.max(1, wurzel.schirmH))
                property color toenung: Qt.alpha(Optik.grund, wurzel.deckung)
                property real offen: Optik.stufe === "glasplus" ? 1 : 0
                property color glanz: Qt.rgba(1, 1, 1, Optik.dunkel ? 0.38 : 0.8)
            }
        }
    }
}
