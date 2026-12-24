import QtQuick
import qs.dienste
import qs.bausteine

// Ein Programm als Karte: Symbol, Name, Kurzbeschreibung, Laden-Knopf. Ein Klick zeigt die Einzelheiten.
Karte {
    id: wurzel

    required property var e
    required property var laden // Laden.qml: Zustand und Aufträge

    height: 96
    radius: Optik.kartenRundung + 2
    color: maus.containsMouse ? Qt.tint(Optik.erhoben, Qt.alpha(Optik.text, 0.03)) : Optik.erhoben

    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: wurzel.laden.oeffne(wurzel.e)
    }
    Symbolbild {
        x: 16
        anchors.verticalCenter: parent.verticalCenter
        e: wurzel.e
        mass: 52
    }
    Column {
        x: 82
        anchors.verticalCenter: parent.verticalCenter
        width: knopf.x - x - 12
        spacing: 3
        Schrift {
            width: parent.width
            text: wurzel.e.name
            font.weight: Font.DemiBold
        }
        Text {
            width: parent.width
            text: wurzel.laden.beschreibung(wurzel.e)
            color: Optik.leise
            font.family: Optik.schrift
            font.pixelSize: Optik.klein
            wrapMode: Text.Wrap
            maximumLineCount: 2
            elide: Text.ElideRight
            lineHeight: 1.05
        }
    }
    Holknopf {
        id: knopf
        anchors.right: parent.right
        anchors.rightMargin: 14
        anchors.verticalCenter: parent.verticalCenter
        da: wurzel.e.da === true
        prozent: wurzel.laden.holt === wurzel.e.paket ? wurzel.laden.prozent : -1
        wartet: wurzel.laden.wartet === wurzel.e.paket
        gesperrt: wurzel.laden.beschaeftigt
        oeffnenGeht: da && wurzel.laden.kannOeffnen(wurzel.e)
        onLaden: wurzel.laden.hole(wurzel.e)
        onOeffnen: wurzel.laden.programmOeffnen(wurzel.e)
    }
}
