import QtQuick
import QtQuick.Layouts
import Quickshell.Widgets
import qs.dienste
import qs.bausteine

// Themen: fertige Looks mit einem Klick, dazu eigene Themen aus dem aktuellen Stand (optik.themen).
// Ein fertiges Thema setzt nur das Aussehen; was es nicht nennt, geht auf die Vorgabe zurück.
// Ein eigenes Thema merkt sich auch Schrift, Animationen und die Form der Leiste.
ColumnLayout {
    id: wurzel
    spacing: 12

    readonly property var aussehen: ["optik.material", "optik.stufe", "optik.durchsichtig", "optik.unschaerfe", "optik.brechung", "optik.glanz", "optik.saettigung", "optik.farbton", "optik.karten", "optik.flaecheDunkel", "optik.flaecheHell", "optik.flaecheToenung", "optik.akzent", "optik.akzentFarbe", "optik.rundung", "optik.kontrast"]
    readonly property var alles: aussehen.concat(["optik.schrift", "optik.schriftKopf", "optik.schriftGroesse", "optik.animation", "leiste.form"])
    readonly property var fertige: [
        { de: "Glas", en: "Glass", w: { "optik.material": "glas" } },
        { de: "Graphit", en: "Graphite", w: { "optik.material": "farbe", "optik.flaecheDunkel": "#1c1d22", "optik.flaecheHell": "#f3f2f7" } },
        { de: "Mitternacht", en: "Midnight", w: { "optik.material": "farbe", "optik.flaecheDunkel": "#151b2c", "optik.flaecheHell": "#ecf1f9", "optik.flaecheToenung": 15, "optik.akzent": "fest", "optik.akzentFarbe": "#5b8def" } },
        { de: "Wald", en: "Forest", w: { "optik.material": "farbe", "optik.flaecheDunkel": "#12211c", "optik.flaecheHell": "#edf4ee", "optik.flaecheToenung": 10, "optik.akzent": "fest", "optik.akzentFarbe": "#22a06b", "optik.rundung": 22 } },
        { de: "Pflaume", en: "Plum", w: { "optik.material": "farbe", "optik.flaecheDunkel": "#231a2b", "optik.flaecheHell": "#f8edf2", "optik.flaecheToenung": 15, "optik.akzent": "fest", "optik.akzentFarbe": "#b05ce0", "optik.rundung": 30 } },
        { de: "Sand", en: "Sand", w: { "optik.material": "farbe", "optik.flaecheDunkel": "#261d18", "optik.flaecheHell": "#f7f1e6", "optik.akzent": "fest", "optik.akzentFarbe": "#f0803c", "optik.rundung": 18 } },
        { de: "Kontrast", en: "Contrast", w: { "optik.material": "farbe", "optik.flaecheDunkel": "#0e0f12", "optik.flaecheHell": "#ffffff", "optik.akzent": "fest", "optik.akzentFarbe": "#2f8fef", "optik.kontrast": true, "optik.rundung": 14 } },
        { de: "Klares Glas", en: "Clear glass", w: { "optik.material": "glas", "optik.stufe": "glas", "optik.durchsichtig": 88, "optik.unschaerfe": 30, "optik.brechung": 70, "optik.glanz": 75, "optik.saettigung": 140, "optik.farbton": 0, "optik.karten": 40 } }
    ]
    readonly property var eigene: (Einstellungen.wert("optik.themen", []) ?? []).filter(t => t && typeof t.name === "string" && t.w && typeof t.w === "object")

    function _gleich(a, b) {
        return JSON.stringify(a) === JSON.stringify(b);
    }
    function _vorgabe(k) {
        return Einstellungen._hole(Einstellungen.vorgaben, k.split("."));
    }
    // Ein fertiges Thema passt, wenn alles Genannte gilt und das Übrige auf der Vorgabe steht.
    function passt(t, fertig) {
        const l = fertig ? aussehen : Object.keys(t.w).filter(k => alles.indexOf(k) >= 0);
        return l.every(k => _gleich(Einstellungen.wert(k), k in t.w ? t.w[k] : _vorgabe(k)));
    }
    function anwenden(t, fertig) {
        for (const k of fertig ? aussehen : alles) {
            if (k in t.w)
                Einstellungen.setze(k, t.w[k]);
            else if (fertig)
                Einstellungen.zuruecksetzen(k);
        }
    }
    function sichere(name) {
        const n = name.trim().slice(0, 40);
        if (n === "")
            return;
        const w = {};
        for (const k of alles)
            w[k] = Einstellungen.wert(k);
        Einstellungen.setze("optik.themen", eigene.filter(t => t.name !== n).concat([{ name: n, w: w }]).slice(-12));
    }
    function loesche(name) {
        Einstellungen.setze("optik.themen", eigene.filter(t => t.name !== name));
    }

    Flow {
        Layout.fillWidth: true
        spacing: 12
        Repeater {
            model: wurzel.fertige
            Kachel {
                fertig: true
            }
        }
        Repeater {
            model: wurzel.eigene
            Kachel {
                fertig: false
            }
        }
    }
    RowLayout {
        spacing: 8
        Suchfeld {
            id: name
            Layout.preferredWidth: 220
            symbol: "bookmark_add"
            hinweis: Sprache.t("Name des Themas", "Theme name")
            onAngenommen: {
                wurzel.sichere(text);
                text = "";
            }
        }
        Knopf {
            symbol: "save"
            text: Sprache.t("Aktuelles sichern", "Save current look")
            enabled: name.text.trim() !== ""
            onGedrueckt: {
                wurzel.sichere(name.text);
                name.text = "";
            }
        }
    }

    // Kleine Vorschau eines Themas: Fläche, Leiste, Fenster und Akzent so, wie das Thema sie zeigt.
    component Kachel: Item {
        id: k
        required property var modelData
        property bool fertig: true
        readonly property var w: modelData.w
        readonly property string titel: fertig ? Sprache.t(modelData.de, modelData.en) : modelData.name
        readonly property bool farbe: (w["optik.material"] ?? wurzel._vorgabe("optik.material")) === "farbe"
        readonly property color grund: farbe ? Optik.flaecheLesbar(w[Optik.dunkel ? "optik.flaecheDunkel" : "optik.flaecheHell"] ?? wurzel._vorgabe(Optik.dunkel ? "optik.flaecheDunkel" : "optik.flaecheHell"), Optik.dunkel) : Optik.dunkel ? "#17181c" : "#f5f5f8"
        readonly property color akzent: (w["optik.akzent"] ?? "auto") === "fest" ? (w["optik.akzentFarbe"] ?? Optik.akzent) : Optik.ausBild
        readonly property real rund: Math.max(2, (w["optik.rundung"] ?? wurzel._vorgabe("optik.rundung")) / 48 * 14)
        readonly property bool aktiv: wurzel.passt(modelData, fertig)
        width: 132
        height: 112
        scale: km.pressed && Bewegung.federn ? 0.96 : 1
        Behavior on scale {
            NumberAnimation {
                duration: Bewegung.effekt
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.federnd
            }
        }
        activeFocusOnTab: true
        Keys.onReturnPressed: wurzel.anwenden(modelData, fertig)
        Keys.onSpacePressed: wurzel.anwenden(modelData, fertig)
        Accessible.role: Accessible.Button
        Accessible.name: titel

        ClippingRectangle {
            id: bild
            width: parent.width
            height: 82
            radius: 12
            color: k.grund
            border.width: k.aktiv || k.activeFocus ? 2 : 1
            border.color: k.aktiv || k.activeFocus ? Optik.akzent : Optik.linie
            // Glas zeigt das eigene Hintergrundbild durch die Fläche.
            Image {
                anchors.fill: parent
                visible: !k.farbe
                source: k.farbe ? "" : Bild.quelle
                sourceSize: Qt.size(160, 90)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
            // Leiste
            Rectangle {
                x: 8
                y: 7
                width: parent.width - 16
                height: 9
                radius: Math.min(4.5, k.rund)
                color: k.farbe ? Qt.tint(k.grund, Optik.dunkel ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05)) : Qt.alpha(Optik.dunkel ? "#202126" : "#ffffff", 0.55)
                border.width: 1
                border.color: Optik.linie
            }
            // Fenster
            Rectangle {
                x: 14
                y: 23
                width: 78
                height: 48
                radius: k.rund * 0.7
                color: k.farbe ? Qt.tint(k.grund, Optik.dunkel ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(1, 1, 1, 0.7)) : Qt.alpha(Optik.dunkel ? "#1d1e23" : "#fbfbfd", 0.82)
                border.width: 1
                border.color: Optik.linie
                Column {
                    x: 8
                    y: 9
                    spacing: 5
                    Rectangle { width: 40; height: 4; radius: 2; color: Optik.text; opacity: 0.8 }
                    Rectangle { width: 52; height: 4; radius: 2; color: Optik.leise; opacity: 0.6 }
                    Rectangle { width: 30; height: 9; radius: 4.5; color: k.akzent }
                }
            }
            // Dock
            Rectangle {
                x: 98
                y: 54
                width: 22
                height: 18
                radius: Math.min(6, k.rund * 0.6)
                color: k.farbe ? Qt.tint(k.grund, Optik.dunkel ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.06)) : Qt.alpha(Optik.dunkel ? "#202126" : "#ffffff", 0.55)
                Rectangle {
                    anchors.centerIn: parent
                    width: 10
                    height: 10
                    radius: 5
                    color: k.akzent
                }
            }
            Rectangle {
                visible: k.aktiv
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.margins: 6
                width: 18
                height: 18
                radius: 9
                color: Optik.akzent
                Symbol {
                    anchors.centerIn: parent
                    name: "check"
                    groesse: 13
                    color: Optik.aufAkzent
                }
            }
        }
        RowLayout {
            anchors.top: bild.bottom
            anchors.topMargin: 6
            width: parent.width
            spacing: 2
            Schrift {
                Layout.fillWidth: true
                horizontalAlignment: k.fertig ? Text.AlignHCenter : Text.AlignLeft
                text: k.titel
                groesse: Optik.klein + 1
                font.weight: k.aktiv ? Font.DemiBold : Font.Normal
            }
            Knopf {
                visible: !k.fertig
                Layout.preferredHeight: 22
                Layout.preferredWidth: 22
                flach: true
                symbol: "close"
                symbolGroesse: 14
                Accessible.name: Sprache.t("Thema löschen", "Delete theme")
                onGedrueckt: wurzel.loesche(k.modelData.name)
            }
        }
        MouseArea {
            id: km
            width: parent.width
            height: bild.height
            cursorShape: Qt.PointingHandCursor
            onClicked: wurzel.anwenden(k.modelData, k.fertig)
        }
    }
}
