import QtQuick
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam

// Eine ganze Kategorie, Liste oder ein Bereich als Raster: nur die sichtbaren Karten werden gebaut (GridView),
// damit auch 900 Spiele auf dem i3 flüssig scrollen. Oben Kopf, Unterkategorien als Pillen und die Sortierung.
GridView {
    id: wurzel

    required property var laden // Laden.qml
    property var zeilen: [] // Katalogzeilen, schon gefiltert und sortiert
    property string symbol: "apps"
    property string titel: ""
    property string zeile: ""
    property var pillen: [] // [[id, de, en, anzahl]] – erste ist „Alle“
    property string pille: ""
    property bool sortierbar: true
    property string sortierung: "beliebt"
    signal pilleGewaehlt(string id)
    signal sortiert(string art)

    readonly property int spalten: Math.max(1, Math.floor((width - 2 * Rahmen.rand + 12) / 312))
    clip: true
    leftMargin: Rahmen.rand - 6
    rightMargin: Rahmen.rand - 6
    bottomMargin: 24
    cellWidth: Math.floor((width - leftMargin - rightMargin) / spalten)
    cellHeight: 108
    cacheBuffer: 320
    reuseItems: true
    boundsBehavior: Flickable.StopAtBounds
    model: zeilen
    // Neue Liste: ganz oben anfangen, mit Kopf
    onZeilenChanged: Qt.callLater(() => contentY = originY)

    header: Column {
        width: wurzel.width - wurzel.leftMargin - wurzel.rightMargin
        spacing: 12
        bottomPadding: 12
        Item {
            width: parent.width
            height: 52
            Rectangle {
                id: zeichen
                x: 6
                anchors.verticalCenter: parent.verticalCenter
                width: 44
                height: 44
                radius: 13
                color: Qt.alpha(Optik.akzent, 0.16)
                Symbol {
                    anchors.centerIn: parent
                    name: wurzel.symbol
                    groesse: 24
                    color: Optik.akzent
                }
            }
            Column {
                anchors.left: zeichen.right
                anchors.leftMargin: 12
                anchors.right: sorte.left
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                Schrift {
                    width: parent.width
                    text: wurzel.titel
                    groesse: Optik.gross + 6
                    font.weight: Font.Bold
                }
                Schrift {
                    width: parent.width
                    text: wurzel.zeile !== "" ? wurzel.zeile : wurzel.zeilen.length === 1 ? Sprache.t("1 Programm", "1 program") : Sprache.t("%1 Programme", "%1 programs").arg(wurzel.zeilen.length.toLocaleString(Sprache.gebiet, "f", 0))
                    leise: true
                }
            }
            Segmente {
                id: sorte
                visible: wurzel.sortierbar
                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                knapp: wurzel.width < 820
                werte: [["beliebt", "Beliebt", "Popular", "local_fire_department"], ["top", "Top bewertet", "Top rated", "star"], ["neu", "Neu", "New", "new_releases"], ["name", "A–Z", "A–Z", "sort_by_alpha"]]
                wert: wurzel.sortierung
                onGewaehlt: id => wurzel.sortiert(id)
            }
        }
        Flow {
            visible: wurzel.pillen.length > 1
            x: 6
            width: parent.width - 12
            spacing: 8
            Repeater {
                model: wurzel.pillen
                Rectangle {
                    id: p
                    required property var modelData
                    readonly property bool an: wurzel.pille === modelData[0]
                    width: pText.implicitWidth + (modelData[3] > 0 ? pZahl.implicitWidth + 8 : 0) + 28
                    height: 32
                    radius: 16
                    color: an ? Optik.akzent : pMaus.containsMouse ? Optik.beruehrt : Optik.erhoben
                    border.width: an ? 0 : 1
                    border.color: Optik.kartenLinie
                    activeFocusOnTab: true
                    Accessible.role: Accessible.RadioButton
                    Accessible.name: pText.text
                    Accessible.checked: an
                    Keys.onReturnPressed: wurzel.pilleGewaehlt(modelData[0])
                    Behavior on color {
                        ColorAnimation {
                            duration: Bewegung.effekt
                        }
                    }
                    Row {
                        anchors.centerIn: parent
                        spacing: 8
                        Schrift {
                            id: pText
                            anchors.verticalCenter: parent.verticalCenter
                            text: Sprache.t(p.modelData[1], p.modelData[2])
                            font.weight: p.an ? Font.DemiBold : Font.Normal
                            color: p.an ? Optik.aufAkzent : Optik.text
                        }
                        Schrift {
                            id: pZahl
                            visible: p.modelData[3] > 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: p.modelData[3]
                            groesse: Optik.klein - 1
                            color: p.an ? Qt.alpha(Optik.aufAkzent, 0.75) : Optik.leise
                            font.features: ({ tnum: 1 })
                        }
                    }
                    MouseArea {
                        id: pMaus
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: wurzel.pilleGewaehlt(p.modelData[0])
                    }
                }
            }
        }
    }

    delegate: Item {
        id: zelle
        required property var modelData
        width: wurzel.cellWidth
        height: wurzel.cellHeight
        Kachel {
            anchors.fill: parent
            anchors.margins: 6
            e: wurzel.laden.eintrag(zelle.modelData)
            laden: wurzel.laden
        }
    }
}
