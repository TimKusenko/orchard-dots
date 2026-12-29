import QtQuick
import qs.dienste
import qs.bausteine
import "zeit.js" as Zeit

// Zeitleiste des Spielers: dünn, beim Überfahren dicker. Darüber eine Blase mit Vorschaubild, Kapitel und Zeit.
// Ziehen spult live, ein Klick springt. Kapitel sind kleine Lücken in der Bahn; bei Streams zeigt sie den Puffer.
// leiste: {leiste, spalten, zeilen, b, h} aus „orchard-video leiste“ – ein Bild mit allen Kacheln, das nur
// verschoben wird (kein Neuladen je Mausbewegung).
Item {
    id: wurzel

    property real position: 0 // ms
    property real dauer: 0
    property real puffer: 0 // 0…1 ab der Position (nur Streams)
    property var kapitel: [] // [[beginn_ms, titel], …]
    property var leiste: null
    readonly property bool zieht: maus.pressed
    readonly property bool ueber: maus.containsMouse || maus.pressed
    property real _hand: 0
    signal springe(real ms)

    implicitHeight: 22
    readonly property real anteil: dauer > 0 ? Math.max(0, Math.min(1, (zieht ? _hand : position) / dauer)) : 0
    // Die Stelle unter der Maus (beim Ziehen die gezogene)
    readonly property real zeigt: zieht ? _hand : Math.max(0, Math.min(1, maus.mouseX / Math.max(1, width))) * dauer
    readonly property int kapitelHier: ueber ? Zeit.kapitelBei(kapitel, zeigt) : -1

    Rectangle {
        id: bahn
        anchors.verticalCenter: parent.verticalCenter
        width: parent.width
        height: wurzel.ueber ? 7 : 4
        radius: height / 2
        color: Qt.rgba(1, 1, 1, 0.25)
        Behavior on height {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        Rectangle {
            visible: wurzel.puffer > 0
            x: parent.width * wurzel.anteil
            width: Math.min(parent.width - x, parent.width * wurzel.puffer * (1 - wurzel.anteil))
            height: parent.height
            radius: parent.radius
            color: Qt.rgba(1, 1, 1, 0.22)
        }
        // Wo die Maus steht: ein heller Schimmer bis dorthin
        Rectangle {
            visible: maus.containsMouse && !wurzel.zieht
            width: Math.max(0, Math.min(parent.width, maus.mouseX))
            height: parent.height
            radius: parent.radius
            color: Qt.rgba(1, 1, 1, 0.18)
        }
        Rectangle {
            width: parent.width * wurzel.anteil
            height: parent.height
            radius: parent.radius
            color: Optik.akzent
        }
        // Kapitel: schmale Lücken (Farbe des Bildes darunter ist nicht bekannt – dunkel wirkt überall)
        Repeater {
            model: wurzel.dauer > 0 ? Math.min(100, wurzel.kapitel.length) : 0
            Rectangle {
                required property int index
                visible: index > 0
                x: bahn.width * wurzel.kapitel[index][0] / wurzel.dauer - 1
                width: 2
                height: bahn.height
                color: Qt.rgba(0, 0, 0, 0.7)
            }
        }
    }
    Rectangle {
        x: bahn.width * wurzel.anteil - width / 2
        anchors.verticalCenter: parent.verticalCenter
        width: wurzel.ueber ? 15 : 0
        height: width
        radius: width / 2
        color: "#ffffff"
        Behavior on width {
            NumberAnimation {
                duration: Bewegung.effekt
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.federnd
            }
        }
    }
    // Blase an der Maus: Vorschaubild (wenn vorhanden), Kapitel, Zeit
    Rectangle {
        id: blase
        readonly property bool bild: ausschnitt.visible
        visible: wurzel.ueber && wurzel.dauer > 0
        y: -height - 10
        x: Math.max(0, Math.min(wurzel.width - width, (wurzel.zieht ? bahn.width * wurzel.anteil : maus.mouseX) - width / 2))
        width: Math.max(bild ? 168 : 0, Math.min(260, Math.max(kapitelText.implicitWidth, zeitText.implicitWidth) + 16))
        height: (bild ? 94 : 0) + (kapitelText.visible ? 20 : 0) + 26
        radius: 10
        color: Qt.rgba(0, 0, 0, 0.78)
        border.width: bild ? 1 : 0
        border.color: Qt.rgba(1, 1, 1, 0.14)
        Item {
            id: ausschnitt
            readonly property var l: wurzel.leiste
            readonly property int n: l ? l.spalten * l.zeilen : 0
            readonly property int kachel: Zeit.kachelBei(wurzel.zeigt, wurzel.dauer, n)
            visible: n > 0 && sprite.status === Image.Ready
            x: 4
            y: 4
            width: 160
            height: 90
            clip: true
            Image {
                id: sprite
                source: ausschnitt.l ? "file://" + ausschnitt.l.leiste.split("/").map(encodeURIComponent).join("/") : ""
                asynchronous: true
                cache: false
                smooth: true
                width: ausschnitt.l ? ausschnitt.l.spalten * 160 : 0
                height: ausschnitt.l ? ausschnitt.l.zeilen * 90 : 0
                x: ausschnitt.l ? -(ausschnitt.kachel % ausschnitt.l.spalten) * 160 : 0
                y: ausschnitt.l ? -Math.floor(ausschnitt.kachel / ausschnitt.l.spalten) * 90 : 0
            }
        }
        Text {
            id: kapitelText
            visible: wurzel.kapitelHier >= 0 && text !== ""
            anchors.horizontalCenter: parent.horizontalCenter
            y: (blase.bild ? 98 : 0) + 4
            width: Math.min(implicitWidth, 244)
            elide: Text.ElideRight
            text: wurzel.kapitelHier >= 0 ? wurzel.kapitel[wurzel.kapitelHier][1] : ""
            color: "#ffffff"
            font.family: Optik.schrift
            font.pixelSize: Optik.klein
            font.weight: Font.DemiBold
        }
        Text {
            id: zeitText
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 5
            color: kapitelText.visible ? Qt.rgba(1, 1, 1, 0.75) : "#ffffff"
            font.family: Optik.schrift
            font.pixelSize: Optik.klein
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
            text: Zeit.dauer(wurzel.zeigt)
        }
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        anchors.topMargin: -6
        anchors.bottomMargin: -6
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        enabled: wurzel.dauer > 0
        function ms(x) {
            return Math.max(0, Math.min(1, x / Math.max(1, width))) * wurzel.dauer;
        }
        onPressed: e => {
            wurzel._hand = ms(e.x);
            wurzel.springe(wurzel._hand);
        }
        onPositionChanged: e => {
            if (pressed) {
                wurzel._hand = ms(e.x);
                ziehTakt.start();
            }
        }
        onReleased: wurzel.springe(wurzel._hand)
    }
    // Beim Ziehen nicht jede Mausbewegung spulen: alle 120 ms reicht und schont den Rechner.
    Timer {
        id: ziehTakt
        interval: 120
        onTriggered: wurzel.springe(wurzel._hand)
    }
}
