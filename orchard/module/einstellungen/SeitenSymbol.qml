import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Symbol einer Einstellungsseite: gezeichnetes weißes Zeichen (bilder/einstellungen/<seite>.svg)
// auf einer runden Fläche – je Seite eigene Farbe („farbig“) oder überall der Akzent („einfarbig“).
Item {
    id: wurzel

    property string seite: ""
    property string zeichen: "" // ohne Seite: Schriftsymbol (z. B. für „Geändert“)
    property color farbe: Optik.akzent
    property int groesse: 24
    readonly property bool einfarbig: Einstellungen.wert("einstellungen.symbolStil", "farbig") === "einfarbig"
    readonly property color grund: einfarbig ? Optik.akzent : farbe

    implicitWidth: groesse
    implicitHeight: groesse
    Rectangle {
        anchors.fill: parent
        radius: Math.round(wurzel.groesse * 0.28)
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.lighter(wurzel.grund, 1.16)
            }
            GradientStop {
                position: 1
                color: Qt.darker(wurzel.grund, 1.06)
            }
        }
        border.width: 1
        border.color: Qt.alpha("white", Optik.dunkel ? 0.12 : 0.22)
    }
    Image {
        anchors.centerIn: parent
        width: Math.round(wurzel.groesse * 0.7)
        height: width
        sourceSize: Qt.size(width * 2, height * 2)
        source: wurzel.seite !== "" ? Quickshell.shellPath("bilder/einstellungen/" + wurzel.seite + ".svg") : ""
        smooth: true
        asynchronous: false
    }
    Symbol {
        visible: wurzel.seite === "" && wurzel.zeichen !== ""
        anchors.centerIn: parent
        name: wurzel.zeichen
        groesse: Math.round(wurzel.groesse * 0.66)
        color: "white"
    }
}
