import QtQuick
import qs.dienste
import qs.bausteine

// Alle Tastenkürzel des Rechners auf einen Blick (F1 oder ?). Esc oder ein Klick daneben schließt.
Item {
    id: wurzel

    signal zu

    readonly property var liste: [
        ["Enter  =", "Ausrechnen", "Calculate"],
        ["Esc", "Feld leeren", "Clear"],
        ["⌫", "Zeichen löschen", "Delete character"],
        ["↑  ↓", "Frühere Rechnungen holen", "Bring back earlier calculations"],
        ["F9", "Vorzeichen wechseln", "Change sign"],
        ["Strg+C", "Ergebnis kopieren", "Copy result"],
        ["Strg+Umschalt+C", "Rechnung mit Ergebnis kopieren", "Copy calculation with result"],
        ["Strg+H", "Verlauf zeigen", "Show history"],
        ["Strg+1 … 4", "Standard, Wissenschaft, Programmierer, Einheiten", "Basic, scientific, programmer, units"],
        ["Strg+D", "Grad oder Bogenmaß", "Degrees or radians"],
        ["Strg+M  Strg+Umschalt+M", "Zum Speicher addieren / abziehen", "Add to / subtract from memory"],
        ["Strg+R", "Speicher abrufen", "Recall memory"],
        ["sin cos ln pi", "Funktionen und Konstanten einfach als Wort tippen", "Just type functions and constants as words"],
        ["& | ^ ~ << >>", "Programmierer: AND OR XOR NOT, schieben", "Programmer: AND OR XOR NOT, shift"],
        ["0x 0b 0o", "Programmierer: Zahl in anderer Basis", "Programmer: number in another base"],
        ["Einheiten: ↑ ↓", "Ausgangseinheit wählen", "Choose the source unit"],
        ["Einheiten: Bild↑ Bild↓", "Art wechseln (Länge, Gewicht …)", "Change kind (length, weight …)"]
    ]

    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Rahmen.inhalt, 0.88)
    }
    MouseArea {
        anchors.fill: parent
        onClicked: wurzel.zu()
    }
    // Deckend, damit nichts von dahinter durch die Schrift scheint
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(parent.width - 32, 560)
        height: Math.min(parent.height - 32, spalte.implicitHeight + 40)
        radius: Optik.kartenRundung + 4
        color: Optik.dunkel ? Qt.lighter(Rahmen.inhalt, 1.25) : Rahmen.inhalt
        border.width: 1
        border.color: Optik.kartenLinie
        MouseArea {
            anchors.fill: parent
        }
        Flickable {
            anchors.fill: parent
            anchors.margins: 20
            contentHeight: spalte.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: spalte
                width: parent.width
                spacing: 6
                Item {
                    width: parent.width
                    height: 34
                    Schrift {
                        anchors.verticalCenter: parent.verticalCenter
                        stufe: "titel"
                        text: Sprache.t("Tastenkürzel", "Keyboard shortcuts")
                    }
                    Knopf {
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        flach: true
                        symbol: "close"
                        Accessible.name: Sprache.t("Schließen", "Close")
                        onGedrueckt: wurzel.zu()
                    }
                }
                Repeater {
                    model: wurzel.liste
                    Item {
                        required property var modelData
                        width: spalte.width
                        height: Math.max(24, beschreibung.implicitHeight)
                        Rectangle {
                            id: kappe
                            width: Math.min(parent.width * 0.42, kuerzel.implicitWidth + 16)
                            height: 24
                            radius: 7
                            color: Optik.erhoben
                            border.width: 1
                            border.color: Optik.kartenLinie
                            Schrift {
                                id: kuerzel
                                anchors.centerIn: parent
                                width: Math.min(implicitWidth, parent.width - 12)
                                stufe: "klein"
                                leise: false
                                text: modelData[0]
                            }
                        }
                        Schrift {
                            id: beschreibung
                            x: parent.width * 0.42 + 12
                            width: parent.width - x
                            anchors.verticalCenter: kappe.verticalCenter
                            wrapMode: Text.Wrap
                            elide: Text.ElideNone
                            text: Sprache.t(modelData[1], modelData[2])
                        }
                    }
                }
            }
        }
    }
}
