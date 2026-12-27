import QtQuick
import qs.dienste
import qs.bausteine

// Mitteilungen auf der Sperre. „anzahl“: eine Pille mit Zahl und Programmen (nichts vom Inhalt),
// „vorschau“: bis zu drei Karten mit Titel und Text, „aus“: nichts. Mit „Vorschau zeigen“ aus (Mitteilungen) gilt immer „anzahl“.
Column {
    id: wurzel

    property var liste: [] // [{ app, titel, text, wann }]
    property bool links: false
    property Item ansicht: null
    property bool echtesGlas: false
    property int hoechstens: 3
    readonly property string art: Einstellungen.wert("mitteilungen.vorschau", true) === false && Einstellungen.wert("sperre.mitteilungen", "anzahl") === "vorschau" ? "anzahl" : Einstellungen.wert("sperre.mitteilungen", "anzahl")

    visible: art !== "aus" && liste.length > 0
    spacing: 8
    width: 360

    // Anzahl
    Item {
        visible: wurzel.art === "anzahl"
        x: wurzel.links ? 0 : (wurzel.width - width) / 2
        width: anzahlReihe.implicitWidth + 32
        height: 40
        SperrGlas {
            ansicht: wurzel.ansicht
            echt: wurzel.echtesGlas
        }
        Row {
            id: anzahlReihe
            anchors.centerIn: parent
            spacing: 8
            Symbol {
                anchors.verticalCenter: parent.verticalCenter
                name: "notifications"
                voll: true
                color: Optik.text
            }
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                readonly property var apps: [...new Set(wurzel.liste.map(m => m.app))]
                text: (wurzel.liste.length === 1 ? Sprache.t("1 Mitteilung", "1 notification") : Sprache.t(wurzel.liste.length + " Mitteilungen", wurzel.liste.length + " notifications")) + " · " + apps.slice(0, 3).join(", ") + (apps.length > 3 ? " …" : "")
                font.weight: Font.Medium
            }
        }
    }
    // Vorschau: neueste oben, dahinter angedeutet, wie viele es noch sind.
    Repeater {
        model: wurzel.art === "vorschau" ? wurzel.liste.slice(0, wurzel.hoechstens) : []
        Item {
            id: karte
            required property var modelData
            required property int index
            width: wurzel.width
            height: 66
            opacity: 1 - index * 0.12
            SperrGlas {
                ansicht: wurzel.ansicht
                echt: wurzel.echtesGlas
                rund: 18
            }
            Rectangle {
                id: punkt
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                width: 36
                height: 36
                radius: 10
                color: Qt.alpha(Optik.akzent, 0.25)
                Schrift {
                    anchors.centerIn: parent
                    text: (karte.modelData.app || "?").charAt(0).toUpperCase()
                    font.weight: Font.DemiBold
                    color: Optik.akzent
                }
            }
            Column {
                anchors {
                    left: punkt.right
                    right: parent.right
                    leftMargin: 12
                    rightMargin: 14
                    verticalCenter: parent.verticalCenter
                }
                spacing: 1
                Item {
                    width: parent.width
                    height: kopfZeile.height
                    Schrift {
                        id: kopfZeile
                        width: parent.width - wann.width - 8
                        text: karte.modelData.titel || karte.modelData.app
                        font.weight: Font.DemiBold
                        elide: Text.ElideRight
                    }
                    Schrift {
                        id: wann
                        anchors.right: parent.right
                        text: karte.modelData.wann ?? ""
                        leise: true
                        groesse: Optik.klein
                    }
                }
                Schrift {
                    width: parent.width
                    visible: text !== ""
                    text: (karte.modelData.text || "").replace(/\s+/g, " ")
                    leise: true
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
            }
        }
    }
    Schrift {
        visible: wurzel.art === "vorschau" && wurzel.liste.length > wurzel.hoechstens
        x: wurzel.links ? 4 : (wurzel.width - width) / 2
        text: Sprache.t("und " + (wurzel.liste.length - wurzel.hoechstens) + " weitere", "and " + (wurzel.liste.length - wurzel.hoechstens) + " more")
        color: "#d9ffffff"
        groesse: Optik.klein
        font.weight: Font.Medium
    }
}
