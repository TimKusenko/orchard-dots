import QtQuick
import qs.dienste

// Grundfläche jedes Panels in der gewählten Optik-Stufe.
// ortX/ortY: Lage dieser Fläche auf dem Bildschirm, damit das Glas den richtigen Bildausschnitt zeigt.
// haftet: "oben", "unten", "links", "rechts" – wächst mit runden Übergängen aus diesem Bildschirmrand.
Item {
    id: wurzel

    property real radius: Optik.rundung
    property real ortX: 0
    property real ortY: 0
    property real schirmB: 1920
    property real schirmH: 1080
    property real deckung: Optik.deckung
    // Fest: die Deckung gilt auch ohne Grafikkarte (sonst nimmt die Ersatzfläche bei Glas 0.9, damit sie lesbar bleibt).
    property bool festeDeckung: false
    property string haftet: ""
    property size bildMass: Optik.bildMass
    readonly property bool mitGpu: GraphicsInfo.api !== GraphicsInfo.Software
    readonly property bool mitGlas: Optik.glas && mitGpu
    readonly property point richtung: haftet === "oben" ? Qt.point(0, -1) : haftet === "unten" ? Qt.point(0, 1) : haftet === "links" ? Qt.point(-1, 0) : haftet === "rechts" ? Qt.point(1, 0) : Qt.point(0, 0)
    // Die Übergänge stehen neben der Fläche über.
    readonly property real eckeB: Math.min(radius, Math.min(width, height) / 2)
    readonly property size polster: Qt.size(richtung.y !== 0 ? eckeB : 0, richtung.x !== 0 ? eckeB : 0)

    Loader {
        anchors.fill: parent
        active: !wurzel.mitGlas && (wurzel.haftet === "" || !wurzel.mitGpu)
        sourceComponent: Rectangle {
            radius: wurzel.radius
            topLeftRadius: wurzel.haftet === "oben" || wurzel.haftet === "links" ? 0 : radius
            topRightRadius: wurzel.haftet === "oben" || wurzel.haftet === "rechts" ? 0 : radius
            bottomLeftRadius: wurzel.haftet === "unten" || wurzel.haftet === "links" ? 0 : radius
            bottomRightRadius: wurzel.haftet === "unten" || wurzel.haftet === "rechts" ? 0 : radius
            color: Qt.alpha(Optik.glasGrund, Optik.glas && !wurzel.festeDeckung ? 0.9 : wurzel.deckung)
            border.width: 1
            border.color: Optik.linie
            // Ein Hauch Licht von oben: gibt der flachen Fläche Tiefe, kostet nichts.
            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: Math.max(0, parent.radius - 1)
                topLeftRadius: Math.max(0, parent.topLeftRadius - 1)
                topRightRadius: Math.max(0, parent.topRightRadius - 1)
                bottomLeftRadius: Math.max(0, parent.bottomLeftRadius - 1)
                bottomRightRadius: Math.max(0, parent.bottomRightRadius - 1)
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.rgba(1, 1, 1, Optik.dunkel ? 0.06 : 0.35) }
                    GradientStop { position: 0.35; color: Qt.rgba(1, 1, 1, 0) }
                }
            }
        }
    }
    Loader {
        anchors.fill: parent
        anchors.leftMargin: -wurzel.polster.width
        anchors.rightMargin: -wurzel.polster.width
        anchors.topMargin: -wurzel.polster.height
        anchors.bottomMargin: -wurzel.polster.height
        active: wurzel.mitGpu && !Optik.glas && wurzel.haftet !== ""
        sourceComponent: ShaderEffect {
            fragmentShader: Qt.resolvedUrl("../shader/flaeche.frag.qsb")
            property real radius: wurzel.radius
            property size groesse: Qt.size(width, height)
            property size polster: wurzel.polster
            property point haft: wurzel.richtung
            property color toenung: Qt.alpha(Optik.glasGrund, wurzel.deckung)
            property color linie: Optik.linie
        }
    }
    Loader {
        anchors.fill: parent
        anchors.leftMargin: -wurzel.polster.width
        anchors.rightMargin: -wurzel.polster.width
        anchors.topMargin: -wurzel.polster.height
        anchors.bottomMargin: -wurzel.polster.height
        active: wurzel.mitGlas
        sourceComponent: Item {
            id: glas
            // Das weichgezeichnete Bild teilen sich alle Glasflächen dieses Fensters (GlasQuelle).
            readonly property var fenster: Window.window
            property var geteilt: null
            function neu() {
                const alt = geteilt;
                geteilt = GlasQuelle.hole(fenster, wurzel.bildMass);
                if (alt)
                    GlasQuelle.gib(alt);
            }
            onFensterChanged: neu()
            Component.onCompleted: neu()
            Component.onDestruction: if (geteilt)
                GlasQuelle.gib(geteilt)
            Connections {
                target: wurzel
                function onBildMassChanged() {
                    glas.neu();
                }
            }
            Rectangle {
                anchors.fill: parent
                radius: wurzel.radius
                color: Qt.alpha(Optik.grund, 0.9)
                visible: glas.geteilt !== null && glas.geteilt.status === Image.Error
            }
            ShaderEffect {
                anchors.fill: parent
                visible: glas.geteilt !== null && glas.geteilt.status !== Image.Error
                fragmentShader: Qt.resolvedUrl("../shader/glas.frag.qsb")
                property var bild: glas.geteilt?.textur ?? platzhalter
                property real radius: wurzel.radius
                property real randBreite: Math.min(30, Math.min(wurzel.width, wurzel.height) * 0.45)
                property real brechung: Math.min(150, wurzel.height * 1.8) * Optik.brechung
                property size groesse: Qt.size(width, height)
                property size polster: wurzel.polster
                property point haft: wurzel.richtung
                property point ort: Qt.point(wurzel.ortX - wurzel.polster.width, wurzel.ortY - wurzel.polster.height)
                property size schirm: Qt.size(Math.max(1, wurzel.schirmB), Math.max(1, wurzel.schirmH))
                property size bildMass: wurzel.bildMass
                property color toenung: Qt.alpha(Optik.glasGrund, wurzel.deckung)
                property color farbton: Qt.alpha(Optik.akzent, Math.max(0.002, Optik.farbton))
                property real glanz: Optik.glanzStaerke
                property real saettigung: Optik.saettigung
                property real offen: Optik.stufe === "glasplus" ? 1 : 0
                property real dunkel: Optik.dunkel ? 1 : 0
            }
            // Bis das geteilte Bild da ist, braucht der Shader trotzdem eine Quelle.
            Item {
                id: platzhalter
                visible: false
                width: 1
                height: 1
                layer.enabled: glas.geteilt === null
            }
        }
    }
}
