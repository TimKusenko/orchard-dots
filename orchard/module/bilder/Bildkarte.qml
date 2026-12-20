import QtQuick
import qs.dienste

// Ein Bild als Karte: abgerundet und, wenn gewünscht, schräg geschnitten.
Item {
    id: karte

    property string datei: ""
    property size ladeMass: Qt.size(0, 320) // klein geladen: viele Bilder in voller Größe passen nicht in den Speicher
    property real schraege: 0
    property real radius: Optik.kartenRundung
    property real dunkel: 0
    property real nah: 1
    property color rand: "transparent"
    property real randBreite: 3
    readonly property alias bild: bild
    readonly property bool mitGpu: GraphicsInfo.api !== GraphicsInfo.Software

    Image {
        id: bild
        anchors.fill: parent
        visible: !karte.mitGpu
        source: Bild.url(karte.datei)
        sourceSize: karte.ladeMass
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        smooth: true
    }
    Loader {
        anchors.fill: parent
        active: karte.mitGpu
        sourceComponent: ShaderEffect {
            fragmentShader: Qt.resolvedUrl("schraeg.frag.qsb")
            property var bild: karte.bild
            property real radius: karte.radius
            property real schraege: karte.schraege
            property real randBreite: karte.randBreite
            property size groesse: Qt.size(width, height)
            property size bildMass: Qt.size(Math.max(1, karte.bild.implicitWidth), Math.max(1, karte.bild.implicitHeight))
            property color rand: karte.rand
            property color leer: Qt.alpha(Optik.grund, 1)
            property real da: karte.bild.status === Image.Ready ? 1 : 0
            property real dunkel: karte.dunkel
            property real nah: karte.nah
            Behavior on da {
                enabled: karte.bild.status === Image.Ready
                NumberAnimation {
                    duration: Bewegung.effekt
                }
            }
        }
    }
}
