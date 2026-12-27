import QtQuick
import qs.dienste
import qs.bausteine

// Eine Zeile in der Feldkarte: Name klein darüber, Wert darunter, rechts ein bis zwei runde Knöpfe.
Item {
    id: wurzel

    property string name: ""
    property string wert: ""
    property bool fest: false
    property bool gross: false
    property bool verweis: false
    property bool strich: false
    property string knopfSymbol: ""
    property string knopfName: ""
    property string zweitSymbol: ""
    property string zweitName: ""
    readonly property real wertRechts: wertText.x + wertText.width
    default property alias dazu: extra.data
    signal knopf
    signal zweit
    signal geklickt

    width: parent?.width ?? 300
    height: visible ? (gross ? 70 : 60) : 0

    Rectangle {
        visible: wurzel.strich
        x: 16
        width: parent.width - 16
        height: 1
        color: Optik.linie
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: 3
        radius: Optik.kartenRundung - 3
        color: maus.containsMouse ? Optik.beruehrt : "transparent"
        Behavior on color {
            ColorAnimation {
                duration: Bewegung.effekt
            }
        }
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: wurzel.geklickt()
    }
    Schrift {
        x: 16
        y: wurzel.gross ? 10 : 10
        text: wurzel.name
        leise: true
        groesse: Optik.klein
    }
    Schrift {
        id: wertText
        x: 16
        y: wurzel.gross ? 28 : 29
        width: Math.min(implicitWidth, knoepfe.x - 24 - (wurzel.gross ? 34 : 0))
        text: wurzel.wert
        elide: Text.ElideRight
        groesse: wurzel.gross ? Optik.gross + 10 : Optik.gross + 1
        font.family: wurzel.fest ? Optik.schriftFest : Optik.schrift
        font.weight: wurzel.gross ? Font.DemiBold : Font.Normal
        font.letterSpacing: wurzel.gross ? 2 : 0
        color: wurzel.verweis ? Optik.akzent : Optik.text
    }
    Item {
        id: extra
        anchors.fill: parent
    }
    Row {
        id: knoepfe
        anchors {
            right: parent.right
            rightMargin: 10
            verticalCenter: parent.verticalCenter
        }
        spacing: 2
        Knopf {
            visible: wurzel.zweitSymbol !== ""
            width: 34
            height: 34
            flach: true
            symbol: wurzel.zweitSymbol
            Accessible.name: wurzel.zweitName
            onGedrueckt: wurzel.zweit()
        }
        Knopf {
            visible: wurzel.knopfSymbol !== ""
            width: 34
            height: 34
            flach: true
            symbol: wurzel.knopfSymbol
            Accessible.name: wurzel.knopfName
            onGedrueckt: wurzel.knopf()
        }
    }
}
