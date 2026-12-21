import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Zeitleiste: Gespieltes als Welle (ruht bei Pause), dahinter eine ruhige Linie. Ziehen oder Pfeiltasten springen.
// laenge 0 (Radio, Stream): nur die Welle, kein Griff.
Item {
    id: wurzel

    property real ort: 0
    property real laenge: 0
    property bool laeuft: false
    property bool springbar: true
    property bool zeiten: true
    signal gesprungen(real sekunden)

    readonly property bool zieht: maus.pressed
    property real _hand: 0
    readonly property real anteil: laenge > 0 ? Math.max(0, Math.min(1, zieht ? _hand : ort / laenge)) : 1
    readonly property real rand: 7
    readonly property real stelle: rand + (width - 2 * rand) * anteil
    readonly property bool sichtbar: visible && (QsWindow.window?.visible ?? true)
    readonly property bool taktet: sichtbar && laeuft && Bewegung.an
    readonly property bool mitGpu: GraphicsInfo.api !== GraphicsInfo.Software

    implicitWidth: 300
    implicitHeight: zeiten ? 40 : 22
    activeFocusOnTab: springbar && laenge > 0
    Accessible.role: Accessible.Slider
    Accessible.name: Sprache.t("Stelle im Lied", "Position in the track")
    Keys.onLeftPressed: gesprungen(Math.max(0, ort - 5))
    Keys.onRightPressed: gesprungen(Math.min(laenge, ort + 5))
    // Selbst merken, ob gemeldet: beim Zerstören ist das Fenster oft schon unsichtbar.
    property bool _gemeldet: false
    function _melde() {
        if (taktet === _gemeldet)
            return;
        _gemeldet = taktet;
        Spektrum.takter += _gemeldet ? 1 : -1;
    }
    onTaktetChanged: _melde()
    Component.onCompleted: _melde()
    Component.onDestruction: if (_gemeldet)
        Spektrum.takter--

    Item {
        id: bahn
        width: parent.width
        height: 22

        ShaderEffect {
            anchors.fill: parent
            visible: wurzel.mitGpu
            fragmentShader: Qt.resolvedUrl("welle.frag.qsb")
            property color farbe: Optik.akzent
            property color rest: Optik.beruehrt
            property size groesse: Qt.size(width, height)
            property real stelle: wurzel.stelle
            property real hub: wurzel.laeuft && Bewegung.an ? 3.6 : 0
            property real phase: Spektrum.zeit * 5.5
            property real welle: 24
            property real dicke: 4
            property real luecke: griff.visible ? griff.width / 2 + 4 : 0
            Behavior on hub {
                NumberAnimation {
                    duration: Bewegung.oeffnen
                    easing.type: Easing.OutCubic
                }
            }
        }
        // Ohne Grafikkarte: zwei gerade Striche.
        Rectangle {
            visible: !wurzel.mitGpu
            anchors.verticalCenter: parent.verticalCenter
            width: parent.width
            height: 4
            radius: 2
            color: Optik.beruehrt
            Rectangle {
                width: wurzel.stelle
                height: parent.height
                radius: 2
                color: Optik.akzent
            }
        }
        Rectangle {
            id: griff
            visible: wurzel.laenge > 0 && wurzel.springbar
            x: wurzel.stelle - width / 2
            anchors.verticalCenter: parent.verticalCenter
            width: maus.containsMouse || wurzel.zieht || wurzel.activeFocus ? 16 : 12
            height: width
            radius: width / 2
            color: Optik.akzent
            border.width: wurzel.activeFocus ? 2 : 0
            border.color: Optik.text
            Behavior on width {
                NumberAnimation {
                    duration: Bewegung.effekt
                }
            }
        }
        MouseArea {
            id: maus
            anchors.fill: parent
            anchors.topMargin: -6
            anchors.bottomMargin: -6
            enabled: wurzel.laenge > 0 && wurzel.springbar
            hoverEnabled: true
            cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
            preventStealing: true
            function anteil(x) {
                return Math.max(0, Math.min(1, (x - wurzel.rand) / Math.max(1, width - 2 * wurzel.rand)));
            }
            onPressed: e => wurzel._hand = anteil(e.x)
            onPositionChanged: e => {
                if (pressed)
                    wurzel._hand = anteil(e.x);
            }
            onReleased: {
                Klang.spiele("regler");
                wurzel.gesprungen(wurzel._hand * wurzel.laenge);
            }
        }
    }
    Schrift {
        visible: wurzel.zeiten
        anchors.top: bahn.bottom
        anchors.topMargin: 2
        text: wurzel.laenge > 0 || wurzel.ort > 0 ? Medien.zeit(wurzel.anteil * wurzel.laenge || wurzel.ort) : ""
        leise: true
        groesse: Optik.klein
        font.features: ({ tnum: 1 })
    }
    Schrift {
        visible: wurzel.zeiten
        anchors.top: bahn.bottom
        anchors.topMargin: 2
        anchors.right: parent.right
        text: wurzel.laenge > 0 ? (wurzel.zieht ? "" : "−") + Medien.zeit(wurzel.zieht ? wurzel.laenge : wurzel.laenge - wurzel.ort) : Sprache.t("Live", "Live")
        leise: true
        groesse: Optik.klein
        font.features: ({ tnum: 1 })
    }
}
