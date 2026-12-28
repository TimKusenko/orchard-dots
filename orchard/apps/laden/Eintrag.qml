import QtQuick
import qs.dienste
import qs.bausteine
import "katalog.js" as K

// Eine Zeile: Symbol, Name, Beschreibung, Quelle als Abzeichen, rechts der Laden-Knopf.
Rectangle {
    id: wurzel

    required property var e
    required property var laden // Laden.qml: Zustand und Aufträge
    // Katalogangaben (Ampel) – auch für Treffer aus der Paketsuche, wenn der Katalog sie kennt
    readonly property var k: e && e.ampel !== undefined ? e : laden.ausKatalog(e)

    height: 60
    radius: Optik.kartenRundung
    color: maus.containsMouse ? Optik.beruehrt : "transparent"

    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: wurzel.laden.oeffne(wurzel.e)
    }
    Symbolbild {
        x: 12
        anchors.verticalCenter: parent.verticalCenter
        e: wurzel.e
        mass: 36
    }
    Column {
        x: 60
        anchors.verticalCenter: parent.verticalCenter
        width: rechts.x - x - 12
        spacing: 2
        Row {
            width: parent.width
            spacing: 8
            Schrift {
                id: name
                width: Math.min(implicitWidth, parent.width - (abzeichen.visible ? abzeichen.width + 8 : 0))
                text: wurzel.laden.anzeigeName(wurzel.e)
                font.weight: Font.DemiBold
            }
            Rectangle {
                id: abzeichen
                visible: wurzel.e.quelle !== "repo"
                anchors.verticalCenter: name.verticalCenter
                width: quelle.implicitWidth + 14
                height: 18
                radius: 9
                color: wurzel.e.quelle === "aur" ? Qt.alpha(Optik.warnung, 0.14) : Optik.beruehrt
                Schrift {
                    id: quelle
                    anchors.centerIn: parent
                    text: wurzel.e.quelle === "aur" ? "AUR" : "Flatpak"
                    groesse: Optik.klein - 2
                    font.weight: Font.DemiBold
                }
            }
        }
        Row {
            width: parent.width
            spacing: 8
            Schrift {
                width: Math.min(implicitWidth, parent.width - (ampel.visible ? ampel.width + 8 : 0))
                text: wurzel.laden.beschreibung(wurzel.e) || wurzel.e.paket
                groesse: Optik.klein
                leise: true
            }
            Row {
                id: ampel
                visible: wurzel.laden.ampelAn && wurzel.k !== null && wurzel.laden.seite !== "installiert"
                anchors.verticalCenter: parent.verticalCenter
                spacing: 5
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 7
                    height: 7
                    radius: 3.5
                    color: Optik[K.ampelFarbe(wurzel.k?.ampel ?? 0)]
                }
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    text: wurzel.k?.grund ?? ""
                    groesse: Optik.klein - 1
                    leise: true
                }
            }
        }
    }
    Holknopf {
        id: rechts
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        da: wurzel.e.da === true
        prozent: wurzel.laden.holt === wurzel.e.paket ? wurzel.laden.prozent : -1
        wartet: wurzel.laden.wartet === wurzel.e.paket
        gesperrt: wurzel.laden.beschaeftigt
        oeffnenGeht: da && wurzel.laden.kannOeffnen(wurzel.e)
        // In der Liste „Installiert“ sagt der Knopf nur noch etwas, wenn er öffnen kann.
        visible: !(da && !oeffnenGeht && wurzel.laden.seite === "installiert")
        onLaden: wurzel.laden.hole(wurzel.e)
        onOeffnen: wurzel.laden.programmOeffnen(wurzel.e)
    }
}
