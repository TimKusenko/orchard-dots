import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Widgets
import qs.dienste
import qs.bausteine

// Cover als Schallplatte mit Rillen und Loch, darum der Klangkranz.
// Dreht nur, solange Musik läuft und man sie sieht – als eine Drehung eines fertigen Bildes, ohne Neuzeichnen.
Item {
    id: wurzel

    property url cover: ""
    property bool laeuft: false
    property bool da: true
    property bool kranz: true
    property real kranzBreite: Math.round(width * 0.17)
    readonly property real scheibeB: kranz ? width - 2 * kranzBreite : width
    readonly property bool sichtbar: visible && (QsWindow.window?.visible ?? true)
    readonly property bool mitGpu: GraphicsInfo.api !== GraphicsInfo.Software
    readonly property bool schaut: kranz && sichtbar && mitGpu

    implicitWidth: 220
    implicitHeight: width
    // Selbst merken, ob gemeldet: beim Zerstören ist das Fenster oft schon unsichtbar.
    property bool _gemeldet: false
    function _melde() {
        if (schaut === _gemeldet)
            return;
        _gemeldet = schaut;
        Spektrum.zuschauer += _gemeldet ? 1 : -1;
    }
    onSchautChanged: _melde()
    Component.onCompleted: _melde()
    Component.onDestruction: if (_gemeldet)
        Spektrum.zuschauer--

    // Klangkranz: 64 Balken in einem einzigen Shader.
    ShaderEffect {
        anchors.fill: parent
        visible: wurzel.kranz && wurzel.mitGpu
        fragmentShader: Qt.resolvedUrl("kranz.frag.qsb")
        readonly property var v: Spektrum.werte
        property vector4d w0: Qt.vector4d(v[0], v[1], v[2], v[3])
        property vector4d w1: Qt.vector4d(v[4], v[5], v[6], v[7])
        property vector4d w2: Qt.vector4d(v[8], v[9], v[10], v[11])
        property vector4d w3: Qt.vector4d(v[12], v[13], v[14], v[15])
        property vector4d w4: Qt.vector4d(v[16], v[17], v[18], v[19])
        property vector4d w5: Qt.vector4d(v[20], v[21], v[22], v[23])
        property vector4d w6: Qt.vector4d(v[24], v[25], v[26], v[27])
        property vector4d w7: Qt.vector4d(v[28], v[29], v[30], v[31])
        property color farbe: Optik.akzent
        property size groesse: Qt.size(width, height)
        property real innen: wurzel.scheibeB / 2 + Math.max(4, wurzel.kranzBreite * 0.16)
        property real lang: wurzel.kranzBreite * 0.78
        property real dicke: Math.max(2.5, wurzel.width / 64)
    }

    Item {
        id: scheibe
        anchors.centerIn: parent
        width: wurzel.scheibeB
        height: width
        // Einmal als Bild zeichnen, danach dreht nur noch die Grafikkarte.
        layer.enabled: true
        layer.smooth: true

        Rectangle {
            anchors.fill: parent
            radius: width / 2
            color: "#141417"
        }
        ClippingRectangle {
            anchors.fill: parent
            anchors.margins: parent.width * 0.025
            radius: width / 2
            color: "transparent"
            Image {
                id: bild
                anchors.fill: parent
                visible: wurzel.da && status === Image.Ready
                source: wurzel.cover
                sourceSize: Qt.size(width * 1.5, height * 1.5)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                retainWhileLoading: true
            }
        }
        // Rillen: feine Ringe, auf dem Cover nur ein Hauch.
        Repeater {
            model: 7
            Rectangle {
                required property int index
                anchors.centerIn: parent
                width: scheibe.width * (0.94 - index * 0.085)
                height: width
                radius: width / 2
                color: "transparent"
                border.width: 1
                border.color: bild.visible ? Qt.rgba(0, 0, 0, 0.16) : Qt.rgba(1, 1, 1, 0.06)
            }
        }
        // Etikett, wenn es kein Cover gibt.
        Rectangle {
            visible: !bild.visible
            anchors.centerIn: parent
            width: parent.width * 0.38
            height: width
            radius: width / 2
            color: Optik.akzent
            Symbol {
                anchors.centerIn: parent
                anchors.verticalCenterOffset: -parent.height * 0.17
                name: "music_note"
                groesse: Math.max(10, parent.width * 0.22)
                color: Optik.aufAkzent
            }
        }
        // Mitte: Ring und Loch.
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 0.16
            height: width
            radius: width / 2
            color: Qt.rgba(0.08, 0.08, 0.09, 0.88)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.14)
            Rectangle {
                anchors.centerIn: parent
                width: parent.width * 0.3
                height: width
                radius: width / 2
                color: Optik.dunkel ? "#0b0b0d" : "#d9d9de"
            }
        }
        // Nur bei laufender Musik: ein pausierter Animator hinge weiter im Zeichentakt.
        // Weiter ab der letzten Stellung, damit die Platte beim Fortsetzen nicht springt.
        RotationAnimator on rotation {
            from: scheibe.rotation % 360
            to: scheibe.rotation % 360 + 360
            duration: 9000
            loops: Animation.Infinite
            running: wurzel.sichtbar && wurzel.da && wurzel.laeuft && Bewegung.an
        }
    }
    // Glanz: steht still, während die Platte darunter dreht – wie Licht auf echtem Vinyl.
    Shape {
        anchors.fill: scheibe
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: "transparent"
            fillGradient: ConicalGradient {
                centerX: scheibe.width / 2
                centerY: scheibe.height / 2
                angle: 40
                GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0) }
                GradientStop { position: 0.08; color: Qt.rgba(1, 1, 1, 0.16) }
                GradientStop { position: 0.16; color: Qt.rgba(1, 1, 1, 0) }
                GradientStop { position: 0.5; color: Qt.rgba(1, 1, 1, 0) }
                GradientStop { position: 0.58; color: Qt.rgba(1, 1, 1, 0.1) }
                GradientStop { position: 0.66; color: Qt.rgba(1, 1, 1, 0) }
                GradientStop { position: 1.0; color: Qt.rgba(1, 1, 1, 0) }
            }
            PathAngleArc {
                centerX: scheibe.width / 2
                centerY: scheibe.height / 2
                radiusX: scheibe.width / 2
                radiusY: radiusX
                startAngle: 0
                sweepAngle: 360
            }
        }
    }
}
