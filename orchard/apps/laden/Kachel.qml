import QtQuick
import qs.dienste
import qs.bausteine
import "katalog.js" as K

// Ein Programm als Karte: Symbol, Name, Kurzbeschreibung, darunter Sterne und „Läuft bei dir?“ als Ampelpunkt,
// rechts der Laden-Knopf. Ein Klick zeigt die Einzelheiten.
Karte {
    id: wurzel

    required property var e
    required property var laden // Laden.qml: Zustand und Aufträge
    // Katalogangaben (Sterne, Ampel) – auch für Einträge aus der Vorschlagsliste, wenn der Katalog sie kennt
    readonly property var k: e && e.ampel !== undefined ? e : laden.ausKatalog(e)
    readonly property bool mitSternen: (k?.stimmen ?? 0) >= 3
    readonly property bool mitAmpel: laden.ampelAn && k !== null

    height: 96
    radius: Optik.kartenRundung + 2
    color: maus.containsMouse ? Qt.tint(Optik.erhoben, Qt.alpha(Optik.text, 0.03)) : Optik.erhoben
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: (e?.name ?? "") + (mitAmpel ? ", " + k.grund : "")
    Keys.onReturnPressed: laden.oeffne(e)
    border.color: activeFocus ? Optik.akzent : Optik.kartenLinie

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
            maximumLineCount: wurzel.mitSternen || wurzel.mitAmpel ? 1 : 2
            elide: Text.ElideRight
            lineHeight: 1.05
        }
        // Sterne · Ampel mit kurzer Begründung
        Row {
            visible: wurzel.mitSternen || wurzel.mitAmpel
            width: parent.width
            height: 17
            spacing: 10
            Row {
                visible: wurzel.mitSternen
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                Symbol {
                    anchors.verticalCenter: parent.verticalCenter
                    name: "star"
                    voll: true
                    groesse: 13
                    color: Optik.vorsicht
                }
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    text: wurzel.k ? K.sterneText(wurzel.k.sterne, Sprache.deutsch) : ""
                    groesse: Optik.klein - 1
                    leise: true
                    font.features: ({ tnum: 1 })
                }
            }
            Row {
                visible: wurzel.mitAmpel
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5
                width: Math.min(implicitWidth, parent.width - (wurzel.mitSternen ? 52 : 0))
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 8
                    height: 8
                    radius: 4
                    color: Optik[K.ampelFarbe(wurzel.k?.ampel ?? 0)]
                }
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.min(implicitWidth, parent.parent.width - 70)
                    text: wurzel.k?.grund ?? ""
                    groesse: Optik.klein - 1
                    leise: true
                }
            }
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
