import QtQuick
import qs.dienste
import qs.bausteine
import "Rechnen.js" as Rechnen

// Was schon gerechnet wurde. Ein Klick nimmt das Ergebnis in die Rechnung.
Karte {
    id: wurzel

    property var liste: []
    signal gewaehlt(string a, real e)
    signal leeren

    radius: Optik.kartenRundung + 4

    Schrift {
        id: titel
        x: 18
        y: 16
        text: Sprache.t("Verlauf", "History")
        groesse: Optik.gross + 3
        font.weight: Font.DemiBold
    }
    Knopf {
        visible: wurzel.liste.length > 0
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: titel.verticalCenter
        flach: true
        symbol: "delete_sweep"
        Accessible.name: Sprache.t("Verlauf leeren", "Clear history")
        onGedrueckt: wurzel.leeren()
    }
    Column {
        anchors.centerIn: parent
        visible: wurzel.liste.length === 0
        spacing: 8
        Symbol {
            anchors.horizontalCenter: parent.horizontalCenter
            name: "history"
            groesse: 44
            color: Optik.leise
        }
        Schrift {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Sprache.t("Noch nichts gerechnet", "Nothing calculated yet")
            leise: true
        }
    }
    ListView {
        anchors {
            fill: parent
            topMargin: 50
            leftMargin: 8
            rightMargin: 8
            bottomMargin: 8
        }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        model: wurzel.liste
        delegate: Item {
            id: zeile
            required property var modelData
            width: ListView.view.width
            height: 58
            Rectangle {
                anchors.fill: parent
                anchors.margins: 2
                radius: Optik.kartenRundung
                color: maus.containsMouse ? Optik.beruehrt : "transparent"
            }
            Schrift {
                x: 12
                y: 8
                width: parent.width - 24
                horizontalAlignment: Text.AlignRight
                text: Rechnen.schoen(zeile.modelData.a) + " ="
                leise: true
                groesse: Optik.klein + 1
                elide: Text.ElideLeft
            }
            Schrift {
                x: 12
                y: 27
                width: parent.width - 24
                horizontalAlignment: Text.AlignRight
                text: Rechnen.zeige(zeile.modelData.e, Sprache.gebiet)
                groesse: Optik.gross + 5
                font.weight: Font.DemiBold
                font.features: ({ tnum: 1 })
            }
            MouseArea {
                id: maus
                anchors.fill: parent
                hoverEnabled: true
                onClicked: wurzel.gewaehlt(zeile.modelData.a, zeile.modelData.e)
            }
        }
    }
}
