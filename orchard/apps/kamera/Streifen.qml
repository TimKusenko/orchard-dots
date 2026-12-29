import QtQuick
import Quickshell.Widgets
import qs.dienste
import qs.bausteine

// Galerie-Streifen (model: ListModel mit „pfad“): die neuesten Aufnahmen als kleine Bilder (neueste links). Klick öffnet die Aufnahme,
// das Papierkorb-Zeichen beim Darüberfahren legt sie weg. Am Ende eine Kachel für alle Aufnahmen.
// Kleine Vorschaubilder (sourceSize 144), keine Effekte je Kachel.
ListView {
    id: wurzel

    property var bilder: ({}) // Pfad → Vorschaubild (Videos)
    signal oeffne(string pfad)
    signal loesche(string pfad)
    signal alle

    function url(p) {
        return "file://" + p.split("/").map(encodeURIComponent).join("/");
    }

    height: 72
    orientation: ListView.Horizontal
    spacing: 8
    interactive: contentWidth > width
    boundsBehavior: Flickable.StopAtBounds
    clip: true
    keyNavigationEnabled: true
    activeFocusOnTab: true
    Accessible.role: Accessible.List
    Accessible.name: Sprache.t("Letzte Aufnahmen", "Recent captures")
    Keys.onShortcutOverride: e => e.accepted = e.key === Qt.Key_Return || e.key === Qt.Key_Delete
    Keys.onReturnPressed: if (currentIndex >= 0)
        oeffne(model.get(currentIndex).pfad)
    Keys.onDeletePressed: if (currentIndex >= 0)
        loesche(model.get(currentIndex).pfad)
    add: Transition {
        NumberAnimation {
            properties: "opacity,scale"
            from: 0.4
            to: 1
            duration: Bewegung.oeffnen
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Bewegung.federnd
        }
    }
    displaced: Transition {
        NumberAnimation {
            property: "x"
            duration: Bewegung.oeffnen
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Bewegung.weich
        }
    }

    delegate: Item {
        id: kachel
        required property string pfad
        required property int index
        readonly property bool video: /\.mp4$/.test(pfad)
        readonly property string vorschau: video ? (wurzel.bilder[pfad] ?? "") : pfad
        width: 72
        height: 72
        Accessible.role: Accessible.Button
        Accessible.name: (video ? Sprache.t("Video ", "Video ") : Sprache.t("Foto ", "Photo ")) + pfad.split("/").pop()
        ClippingRectangle {
            anchors.fill: parent
            radius: 12
            color: Qt.rgba(1, 1, 1, 0.08)
            border.width: wurzel.activeFocus && wurzel.currentIndex === kachel.index ? 2 : 1
            border.color: wurzel.activeFocus && wurzel.currentIndex === kachel.index ? Optik.akzent : Qt.rgba(1, 1, 1, 0.16)
            Image {
                anchors.fill: parent
                source: kachel.vorschau !== "" ? wurzel.url(kachel.vorschau) : ""
                sourceSize: Qt.size(144, 144)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: false
            }
            Symbol {
                visible: kachel.video
                anchors.left: parent.left
                anchors.bottom: parent.bottom
                anchors.margins: 5
                name: "videocam"
                voll: true
                groesse: 16
                color: "#ffffff"
            }
        }
        MouseArea {
            id: km
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: wurzel.oeffne(kachel.pfad)
        }
        Rectangle {
            visible: km.containsMouse || lm.containsMouse
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 4
            width: 26
            height: 26
            radius: 13
            color: lm.containsMouse ? "#d93a30" : Qt.rgba(0, 0, 0, 0.62)
            Accessible.role: Accessible.Button
            Accessible.name: Sprache.t("In den Papierkorb", "Move to trash")
            Symbol {
                anchors.centerIn: parent
                name: "delete"
                groesse: 16
                color: "#ffffff"
            }
            MouseArea {
                id: lm
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: wurzel.loesche(kachel.pfad)
            }
        }
    }
    footer: Item {
        width: 80
        height: 72
        Rectangle {
            x: 8
            width: 72
            height: 72
            radius: 12
            color: fm.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(1, 1, 1, 0.07)
            border.width: 1
            border.color: Qt.rgba(1, 1, 1, 0.16)
            Accessible.role: Accessible.Button
            Accessible.name: Sprache.t("Alle Aufnahmen in Fotos", "All captures in Photos")
            Column {
                anchors.centerIn: parent
                spacing: 2
                Symbol {
                    anchors.horizontalCenter: parent.horizontalCenter
                    name: "photo_library"
                    groesse: 22
                    color: "#ffffff"
                }
                Schrift {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: Sprache.t("Alle", "All")
                    stufe: "klein"
                    color: Qt.rgba(1, 1, 1, 0.8)
                }
            }
            MouseArea {
                id: fm
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: wurzel.alle()
            }
        }
    }
}
