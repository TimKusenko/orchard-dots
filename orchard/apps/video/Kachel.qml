import QtQuick
import Quickshell.Widgets
import qs.dienste
import qs.bausteine
import "zeit.js" as Zeit

// Ein Video als Vorschaubild 16:9 mit Länge unten rechts, Fortschrittsbalken (wenn angefangen)
// und Titel darunter. Klick spielt, Rechtsklick öffnet das Menü. Ordner zeigen sich als Stapel.
Item {
    id: wurzel

    property string titel: ""
    property string zeile: "" // leise zweite Zeile
    property string bild: "" // Pfad zum Vorschaubild
    property int dauer: 0
    property real anteil: 0 // schon gesehen, 0…1
    property bool ordner: false
    property int anzahl: 0 // Videos im Ordner
    property bool fertig: false // ganz gesehen: kleiner Haken oben rechts
    property string symbol: ordner ? "folder" : "movie"
    signal oeffnen
    signal menue(real x, real y)

    implicitWidth: 240
    implicitHeight: Math.round(width * 9 / 16) + 52
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: titel
    Keys.onReturnPressed: oeffnen()
    Keys.onSpacePressed: oeffnen()

    // Ordner: zwei angedeutete Blätter dahinter
    Repeater {
        model: wurzel.ordner ? 2 : 0
        Rectangle {
            required property int index
            x: (index + 1) * 7
            y: -(index + 1) * 4
            width: flaeche.width - (index + 1) * 14
            height: flaeche.height
            radius: flaeche.radius
            color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.07 - index * 0.025) : Qt.rgba(0, 0, 0, 0.07 - index * 0.025)
        }
    }
    ClippingRectangle {
        id: flaeche
        width: parent.width
        height: Math.round(width * 9 / 16)
        radius: Math.max(8, Math.min(Optik.kartenRundung, 18))
        color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.07) : Qt.rgba(0, 0, 0, 0.06)
        border.width: wurzel.activeFocus ? 2 : 0
        border.color: Optik.akzent
        scale: maus.containsMouse ? 1.025 : 1
        Behavior on scale {
            NumberAnimation {
                duration: Bewegung.effekt
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.weich
            }
        }
        Symbol {
            anchors.centerIn: parent
            visible: vorschau.status !== Image.Ready
            name: wurzel.symbol
            groesse: Math.max(20, flaeche.height * 0.3)
            color: Optik.leise
        }
        Image {
            id: vorschau
            anchors.fill: parent
            source: wurzel.bild !== "" ? "file://" + wurzel.bild.split("/").map(encodeURIComponent).join("/") : ""
            sourceSize: Qt.size(480, 270)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
            cache: false
            opacity: status === Image.Ready ? 1 : 0
            Behavior on opacity {
                NumberAnimation {
                    duration: Bewegung.effekt
                }
            }
        }
        // Unten ein leichter Schatten, damit Länge und Balken auf jedem Bild lesbar sind.
        Rectangle {
            anchors.bottom: parent.bottom
            width: parent.width
            height: 44
            visible: vorschau.status === Image.Ready
            gradient: Gradient {
                GradientStop {
                    position: 0
                    color: "transparent"
                }
                GradientStop {
                    position: 1
                    color: Qt.rgba(0, 0, 0, 0.45)
                }
            }
        }
        Rectangle {
            visible: wurzel.dauer > 0 || wurzel.ordner
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            anchors.margins: 8
            anchors.bottomMargin: wurzel.anteil > 0 ? 14 : 8
            width: laenge.implicitWidth + 14
            height: 22
            radius: 11
            color: Qt.rgba(0, 0, 0, 0.62)
            Text {
                id: laenge
                anchors.centerIn: parent
                text: wurzel.ordner ? wurzel.anzahl + " ▸" : Zeit.dauer(wurzel.dauer)
                color: "#ffffff"
                font.family: Optik.schrift
                font.pixelSize: Optik.klein
                font.weight: Font.DemiBold
                font.features: { "tnum": 1 }
            }
        }
        // Ganz gesehen: ruhiger Haken oben rechts
        Rectangle {
            visible: wurzel.fertig
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 8
            width: 24
            height: 24
            radius: 12
            color: Qt.rgba(0, 0, 0, 0.62)
            Symbol {
                anchors.centerIn: parent
                name: "check"
                groesse: 16
                color: "#ffffff"
            }
        }
        // Fortschritt: wie weit man schon gesehen hat
        Rectangle {
            visible: wurzel.anteil > 0
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 6
            x: 8
            width: parent.width - 16
            height: 4
            radius: 2
            color: Qt.rgba(1, 1, 1, 0.35)
            Rectangle {
                width: parent.width * wurzel.anteil
                height: parent.height
                radius: 2
                color: Optik.akzent
            }
        }
        // Beim Überfahren: runder Abspielknopf in der Mitte
        Rectangle {
            anchors.centerIn: parent
            visible: !wurzel.ordner
            width: 48
            height: 48
            radius: 24
            color: Qt.rgba(0, 0, 0, 0.5)
            opacity: maus.containsMouse ? 1 : 0
            scale: maus.containsMouse ? 1 : 0.85
            Behavior on opacity {
                NumberAnimation {
                    duration: Bewegung.effekt
                }
            }
            Behavior on scale {
                NumberAnimation {
                    duration: Bewegung.effekt
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Bewegung.federnd
                }
            }
            Symbol {
                anchors.centerIn: parent
                anchors.horizontalCenterOffset: 2
                name: "play_arrow"
                voll: true
                groesse: 28
                color: "#ffffff"
            }
        }
    }
    Schrift {
        id: name
        anchors.top: flaeche.bottom
        anchors.topMargin: 9
        width: parent.width
        text: wurzel.titel
        font.weight: Font.DemiBold
        color: wurzel.fertig ? Optik.leise : Optik.text
    }
    Schrift {
        anchors.top: name.bottom
        anchors.topMargin: 2
        width: parent.width
        stufe: "klein"
        text: wurzel.zeile
    }
    MouseArea {
        id: maus
        anchors.fill: flaeche
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: e => {
            if (e.button === Qt.RightButton)
                wurzel.menue(e.x, e.y);
            else
                wurzel.oeffnen();
        }
    }
}
