import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Eigener Farbwähler für jede Farb-Einstellung: Farbfeld (Sättigung/Helligkeit), Farbton-Leiste,
// Hex-Eingabe, Vorschläge und die zuletzt benutzten Farben (optik.farbenZuletzt).
// Beim Ziehen ändert sich die Einstellung gleich mit (kurz gebremst), beim Loslassen merkt er sich die Farbe.
Item {
    id: wurzel

    property string farbe: "#5b8def" // gespeicherter Wert
    property var vorschlaege: ["#5b8def", "#7c6cf0", "#b05ce0", "#e0557b", "#f2545b", "#f0803c", "#e6a117", "#22a06b", "#14a3a3", "#2f8fef", "#8a94a6"]
    property string lesbar: "" // "dunkel"/"hell": Flächenfarbe, Optik passt sie für lesbaren Text an
    signal gewaehlt(string farbe)

    // Arbeitsstand in HSV; der Farbton bleibt erhalten, auch wenn die Farbe grau wird.
    property real h: 0.6
    property real s: 0.6
    property real v: 0.9
    readonly property color jetzt: Qt.hsva(h, s, v, 1)
    readonly property string hex: _hex(jetzt)
    readonly property var zuletzt: (Einstellungen.wert("optik.farbenZuletzt", []) ?? []).filter(f => /^#[0-9a-f]{6}$/.test(f)).slice(0, 8)

    function _hex(c) {
        const z = x => Math.round(Math.max(0, Math.min(1, x)) * 255).toString(16).padStart(2, "0");
        return "#" + z(c.r) + z(c.g) + z(c.b);
    }
    function uebernimm(text) {
        const c = Qt.color(text);
        if (c.hsvSaturation > 0.001 && c.hsvHue >= 0)
            h = c.hsvHue;
        s = c.hsvSaturation;
        v = c.hsvValue;
    }
    function merke(f) {
        const l = [f].concat(zuletzt.filter(x => x !== f)).slice(0, 8);
        Einstellungen.setze("optik.farbenZuletzt", l);
    }
    // Sofort setzen (Klick auf einen Vorschlag, Hex-Eingabe) oder beim Ziehen gebremst.
    function waehle(f, gleich) {
        if (gleich) {
            bremse.stop();
            uebernimm(f);
            if (f !== farbe)
                gewaehlt(f);
            merke(f);
        } else
            bremse.restart();
    }
    Component.onCompleted: uebernimm(farbe)
    onFarbeChanged: if (!feldMaus.pressed && !tonMaus.pressed && _hex(Qt.color(farbe)) !== hex)
        uebernimm(farbe)
    Timer {
        id: bremse
        interval: 90
        onTriggered: if (wurzel.hex !== wurzel.farbe)
            wurzel.gewaehlt(wurzel.hex)
    }

    implicitHeight: reihe.implicitHeight
    RowLayout {
        id: reihe
        width: parent.width
        spacing: 18

        // Farbfeld und Farbton-Leiste
        ColumnLayout {
            Layout.alignment: Qt.AlignTop
            spacing: 12
            Rectangle {
                id: feld
                Layout.preferredWidth: 236
                Layout.preferredHeight: 150
                radius: Math.max(6, Optik.kartenRundung - 6)
                color: Qt.hsva(wurzel.h, 1, 1, 1)
                border.width: 1
                border.color: Optik.linie
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0; color: "#ffffff" }
                        GradientStop { position: 1; color: "#00ffffff" }
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#00000000" }
                        GradientStop { position: 1; color: "#000000" }
                    }
                }
                Rectangle {
                    x: wurzel.s * parent.width - width / 2
                    y: (1 - wurzel.v) * parent.height - height / 2
                    width: 18
                    height: 18
                    radius: 9
                    color: wurzel.jetzt
                    border.width: 3
                    border.color: "#ffffff"
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: -1
                        radius: width / 2
                        color: "transparent"
                        border.width: 1
                        border.color: Qt.rgba(0, 0, 0, 0.35)
                    }
                }
                MouseArea {
                    id: feldMaus
                    anchors.fill: parent
                    preventStealing: true
                    cursorShape: Qt.CrossCursor
                    function nimm(m) {
                        wurzel.s = Math.max(0, Math.min(1, m.x / width));
                        wurzel.v = Math.max(0, Math.min(1, 1 - m.y / height));
                        wurzel.waehle(wurzel.hex, false);
                    }
                    onPressed: m => nimm(m)
                    onPositionChanged: m => nimm(m)
                    onReleased: wurzel.waehle(wurzel.hex, true)
                }
                Accessible.role: Accessible.Slider
                Accessible.name: Sprache.t("Sättigung und Helligkeit", "Saturation and brightness")
            }
            Rectangle {
                id: ton
                Layout.preferredWidth: 236
                Layout.preferredHeight: 14
                radius: 7
                border.width: 1
                border.color: Optik.linie
                gradient: Gradient {
                    orientation: Gradient.Horizontal
                    GradientStop { position: 0 / 6; color: "#ff0000" }
                    GradientStop { position: 1 / 6; color: "#ffff00" }
                    GradientStop { position: 2 / 6; color: "#00ff00" }
                    GradientStop { position: 3 / 6; color: "#00ffff" }
                    GradientStop { position: 4 / 6; color: "#0000ff" }
                    GradientStop { position: 5 / 6; color: "#ff00ff" }
                    GradientStop { position: 6 / 6; color: "#ff0000" }
                }
                Rectangle {
                    x: wurzel.h * parent.width - width / 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: 20
                    height: 20
                    radius: 10
                    color: Qt.hsva(wurzel.h, 1, 1, 1)
                    border.width: 3
                    border.color: "#ffffff"
                }
                MouseArea {
                    id: tonMaus
                    anchors.fill: parent
                    anchors.margins: -6
                    preventStealing: true
                    function nimm(m) {
                        wurzel.h = Math.max(0, Math.min(0.9999, (m.x - 6) / ton.width));
                        if (wurzel.s < 0.05)
                            wurzel.s = 0.6; // auf Grau zeigt der Farbton sonst nichts
                        wurzel.waehle(wurzel.hex, false);
                    }
                    onPressed: m => nimm(m)
                    onPositionChanged: m => nimm(m)
                    onReleased: wurzel.waehle(wurzel.hex, true)
                }
                Accessible.role: Accessible.Slider
                Accessible.name: Sprache.t("Farbton", "Hue")
            }
        }

        // Vorschau, Hex, Vorschläge, zuletzt benutzt
        ColumnLayout {
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignTop
            spacing: 10
            RowLayout {
                spacing: 10
                // Links die gespeicherte, rechts die neue Farbe.
                Row {
                    Rectangle {
                        width: 26
                        height: 36
                        topLeftRadius: 10
                        bottomLeftRadius: 10
                        color: wurzel.farbe
                    }
                    Rectangle {
                        width: 26
                        height: 36
                        topRightRadius: 10
                        bottomRightRadius: 10
                        color: wurzel.jetzt
                    }
                }
                Suchfeld {
                    id: hexFeld
                    Layout.preferredWidth: 132
                    symbol: "tag"
                    loeschbar: false
                    hinweis: "#rrggbb"
                    text: wurzel.hex
                    function nimm() {
                        let t = text.trim().toLowerCase();
                        if (/^[0-9a-f]{6}$/.test(t))
                            t = "#" + t;
                        if (/^#[0-9a-f]{3}$/.test(t))
                            t = "#" + t[1] + t[1] + t[2] + t[2] + t[3] + t[3];
                        if (/^#[0-9a-f]{6}$/.test(t))
                            wurzel.waehle(t, true);
                        text = Qt.binding(() => wurzel.hex);
                    }
                    onAngenommen: nimm()
                    feld.onActiveFocusChanged: if (!feld.activeFocus)
                        nimm()
                }
                Schrift {
                    readonly property color wirkt: Optik.flaecheLesbar(wurzel.farbe, wurzel.lesbar === "dunkel")
                    Layout.fillWidth: true
                    visible: wurzel.lesbar !== "" && wurzel._hex(wirkt) !== wurzel.farbe
                    wrapMode: Text.Wrap
                    leise: true
                    groesse: Optik.klein
                    text: Sprache.t("Wird für lesbaren Text etwas angepasst.", "Adjusted a little to keep text readable.")
                }
            }
            Schrift {
                text: Sprache.t("Vorschläge", "Suggestions")
                leise: true
                groesse: Optik.klein
            }
            Flow {
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: wurzel.vorschlaege
                    Tupfer {}
                }
            }
            Schrift {
                visible: wurzel.zuletzt.length > 0
                text: Sprache.t("Zuletzt benutzt", "Recently used")
                leise: true
                groesse: Optik.klein
            }
            Flow {
                visible: wurzel.zuletzt.length > 0
                Layout.fillWidth: true
                spacing: 8
                Repeater {
                    model: wurzel.zuletzt
                    Tupfer {}
                }
            }
        }
    }

    // Ein runder Farbtupfer: Klick wählt ihn.
    component Tupfer: Rectangle {
        id: t
        required property string modelData
        readonly property bool gewaehlt: modelData.toLowerCase() === wurzel.farbe.toLowerCase()
        width: 26
        height: 26
        radius: 13
        color: modelData
        border.width: 1
        border.color: Optik.linie
        scale: tm.containsMouse && Bewegung.federn ? 1.12 : 1
        Behavior on scale {
            NumberAnimation {
                duration: Bewegung.effekt
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.federnd
            }
        }
        Rectangle {
            visible: t.gewaehlt || t.activeFocus
            anchors.centerIn: parent
            width: parent.width + 8
            height: parent.height + 8
            radius: width / 2
            color: "transparent"
            border.width: 2
            border.color: Optik.akzent
        }
        activeFocusOnTab: true
        Keys.onReturnPressed: wurzel.waehle(modelData, true)
        Keys.onSpacePressed: wurzel.waehle(modelData, true)
        Accessible.role: Accessible.Button
        Accessible.name: modelData
        MouseArea {
            id: tm
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: wurzel.waehle(t.modelData, true)
        }
    }
}
