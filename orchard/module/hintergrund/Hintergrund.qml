import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.dienste

// Hintergrundbild mit Übergang beim Wechsel. Das alte Bild wird danach freigegeben.
PanelWindow {
    id: fenster

    required property var modelData
    screen: modelData
    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Background
    WlrLayershell.namespace: "orchard-hintergrund"
    color: Optik.grund

    property Image vorn: a
    property Image hinten: b
    property bool laeuft: false
    property real art: 0
    property vector4d werte: Qt.vector4d(0, 0, 0, 0)

    // Nummern wie im Shader uebergang.frag.
    readonly property var arten: ({
            ueberblenden: 0, teilen: 1, kreis: 2, wischen: 3, farbe: 4, welle: 5, streifen: 6, uhr: 7, waben: 8, tinte: 9
        })

    function wechsle() {
        if (laeuft) {
            lauf.stop();
            fertig();
        }
        if (vorn.source == Bild.quelle)
            return;
        if (vorn.status !== Image.Ready) {
            vorn.source = Bild.quelle;
            return;
        }
        hinten.source = Bild.quelle;
        if (hinten.status === Image.Ready)
            los();
    }
    function los() {
        if (laeuft || hinten.source == "" || hinten.source != Bild.quelle)
            return;
        const namen = Object.keys(arten);
        let name = Einstellungen.wert("bild.uebergang", "zufall");
        if (name === "keiner" || !Bewegung.an || GraphicsInfo.api === GraphicsInfo.Software) {
            fertig();
            return;
        }
        if (namen.indexOf(name) < 0)
            name = namen[Math.floor(Math.random() * namen.length)];
        art = arten[name];
        werte = _werte(name);
        laeuft = true;
        lauf.restart();
    }
    function _werte(name) {
        const z = Math.random;
        switch (name) {
        case "teilen":
            return Qt.vector4d(z() < 0.5 ? 0 : 1, 0, 0, 0);
        case "wischen":
        case "welle":
            return Qt.vector4d(Math.floor(z() * 8), 0.06, 3, 0);
        case "streifen":
            return Qt.vector4d(Math.floor(z() * 4), 12, 0, 0);
        default:
            return Qt.vector4d(0, 0, z() * 10, 0);
        }
    }
    function fertig() {
        const alt = vorn;
        vorn = hinten;
        hinten = alt;
        laeuft = false;
        hinten.source = "";
    }

    Connections {
        target: Bild
        function onQuelleChanged() {
            fenster.wechsle();
        }
    }
    Component.onCompleted: wechsle()

    component BildTeil: Image {
        anchors.fill: parent
        fillMode: Image.PreserveAspectCrop
        asynchronous: true
        cache: false
        sourceSize: Qt.size(fenster.width * (fenster.screen?.devicePixelRatio ?? 1), 0)
        visible: fenster.vorn === this && !fenster.laeuft
        onStatusChanged: {
            if (status === Image.Error && source == Bild.quelle) {
                console.warn("Bild lässt sich nicht laden:", Bild.datei);
                Bild.kaputt = Bild.gewaehlt;
            } else if (status === Image.Ready && fenster.hinten === this)
                fenster.los();
        }
    }
    BildTeil {
        id: a
    }
    BildTeil {
        id: b
    }

    Loader {
        anchors.fill: parent
        active: fenster.laeuft
        sourceComponent: ShaderEffect {
            property var from: ShaderEffectSource {
                sourceItem: fenster.vorn
                live: false
            }
            property var to: ShaderEffectSource {
                sourceItem: fenster.hinten
                live: false
            }
            property real progress: fenster.fortschritt
            property real transitionType: fenster.art
            property size itemSize: Qt.size(width, height)
            property point origin: Qt.point(0.5, 0.5)
            property vector4d params: fenster.werte
            property color tint: Optik.akzent
            fragmentShader: Qt.resolvedUrl("../../shader/uebergang.frag.qsb")
        }
    }
    property real fortschritt: 0
    NumberAnimation {
        id: lauf
        target: fenster
        property: "fortschritt"
        from: 0
        to: 1
        duration: Math.round(Math.max(100, Einstellungen.wert("bild.dauer", 900)) / Math.max(0.25, Bewegung.tempo))
        easing.type: Easing.InOutCubic
        onFinished: fenster.fertig()
    }
}
