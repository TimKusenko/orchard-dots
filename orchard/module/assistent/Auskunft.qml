import QtQuick
import qs.dienste
import qs.bausteine

// Antwort ohne KI: große Zahl, ein Satz, darunter die Einzelheiten mit kleinen Balken.
Item {
    id: wurzel

    property var a: ({})
    readonly property var q: Ki.alleSchnell.find(x => x.id === a.id) ?? Ki.alleSchnell[0]
    height: karte.height + 12

    Karte {
        id: karte
        width: parent.width
        height: spalte.implicitHeight + 28
        Column {
            id: spalte
            x: 14
            y: 14
            width: parent.width - 28
            spacing: 8
            Row {
                spacing: 7
                Symbol {
                    anchors.verticalCenter: parent.verticalCenter
                    name: wurzel.q.symbol
                    groesse: 16
                    color: Optik.akzent
                }
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Sprache.t(wurzel.q.frageDe, wurzel.q.frageEn)
                    leise: true
                }
            }
            Tippt {
                visible: wurzel.a.laedt === true
            }
            Schrift {
                width: parent.width
                visible: wurzel.a.laedt !== true
                text: wurzel.a.gross ?? ""
                groesse: Optik.gross + 11
                font.weight: Font.Bold
                color: wurzel.a.gut === false ? Optik.warnung : Optik.text
            }
            Balken {
                width: parent.width
                height: 7
                visible: wurzel.a.anteil !== undefined
                wert: wurzel.a.anteil ?? 0
                warnt: wurzel.a.gut === false
            }
            Schrift {
                width: parent.width
                visible: text !== ""
                text: wurzel.a.zeile ?? ""
                wrapMode: Text.Wrap
                leise: true
            }
            Repeater {
                model: wurzel.a.werte ?? []
                Item {
                    id: zeile
                    required property var modelData
                    readonly property bool balken: modelData[2] !== null && modelData[2] !== undefined
                    width: spalte.width
                    height: balken ? 32 : 24
                    Schrift {
                        width: parent.width - wert.width - 12
                        height: 22
                        text: zeile.modelData[0]
                    }
                    Schrift {
                        id: wert
                        anchors.right: parent.right
                        width: Math.min(implicitWidth, parent.width * 0.62)
                        height: 22
                        text: zeile.modelData[1]
                        leise: zeile.balken
                        elide: Text.ElideMiddle
                    }
                    Balken {
                        y: 24
                        width: parent.width
                        height: 4
                        visible: zeile.balken
                        wert: zeile.modelData[2] ?? 0
                        warnt: wert > 0.92
                    }
                }
            }
            Schrift {
                visible: wurzel.a.laedt !== true
                text: Sprache.t("Ohne KI, direkt von diesem Computer", "Without AI, straight from this computer")
                leise: true
                opacity: 0.8
                groesse: Optik.klein
            }
        }
    }
    component Balken: Rectangle {
        property real wert: 0
        property bool warnt: false
        radius: height / 2
        color: Optik.dunkel ? Optik.beruehrt : Qt.rgba(0, 0, 0, 0.08)
        Rectangle {
            width: Math.max(parent.height, parent.width * Math.min(1, parent.wert))
            height: parent.height
            radius: parent.radius
            color: parent.warnt ? Optik.warnung : Optik.akzent
        }
    }
}
