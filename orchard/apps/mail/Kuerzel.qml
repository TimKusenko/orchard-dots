import QtQuick
import qs.dienste
import qs.bausteine

// Übersicht der Tastenkürzel über der App. Ein Klick daneben oder eine Taste schließt sie.
Item {
    id: wurzel

    property bool einzeln: true
    signal zu

    function taste(t) {
        return Sprache.deutsch ? t : t.replace(/Strg/g, "Ctrl").replace(/Umschalt/g, "Shift").replace(/Entf/g, "Del");
    }

    readonly property var gruppen: [
        [Sprache.t("Lesen", "Reading"), [
                ["↑ ↓", "J K", Sprache.t("Vorige / nächste E-Mail", "Previous / next email")],
                ["Strg+1 … 3", "", Sprache.t("Eingang, Markiert, Entwürfe", "Inbox, Flagged, Drafts")],
                ["Strg+F", "/", Sprache.t("Suchen", "Search")],
                ["Strg+Umschalt+N", "", Sprache.t("Alle Konten abrufen", "Get all new mail")]]],
        [Sprache.t("Schreiben", "Writing"), [
                ["Strg+N", "C", Sprache.t("Neue E-Mail", "New email")],
                ["Strg+R", "R", Sprache.t("Antworten", "Reply")],
                ["Strg+Umschalt+R", "A", Sprache.t("Allen antworten", "Reply all")],
                ["Strg+Umschalt+F", "F", Sprache.t("Weiterleiten", "Forward")]]],
        [Sprache.t("Ordnen", "Organising"), [
                ["Strg+Umschalt+A", "E", Sprache.t("Archivieren", "Archive")],
                ["Entf", "#", Sprache.t("Löschen", "Delete")],
                ["Strg+Umschalt+U", "U", Sprache.t("Gelesen / ungelesen", "Read / unread")],
                ["Strg+Umschalt+L", "S", Sprache.t("Markieren", "Flag")],
                ["Strg+Z", "", Sprache.t("Verschieben rückgängig", "Undo move")]]]
    ]

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, Optik.dunkel ? 0.45 : 0.25)
        MouseArea {
            anchors.fill: parent
            onClicked: wurzel.zu()
        }
    }
    Rectangle {
        id: karte
        anchors.centerIn: parent
        width: Math.min(parent.width - 40, 560)
        height: Math.min(parent.height - 40, spalte.height + 48)
        radius: Optik.kartenRundung
        color: Optik.grund
        border.width: 1
        border.color: Optik.kartenLinie
        Accessible.role: Accessible.Dialog
        Accessible.name: Sprache.t("Tastenkürzel", "Keyboard shortcuts")
        MouseArea {
            anchors.fill: parent
        }
        Flickable {
            anchors.fill: parent
            anchors.margins: 24
            contentHeight: spalte.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: spalte
                width: parent.width
                spacing: 6
                Schrift {
                    width: parent.width
                    text: Sprache.t("Tastenkürzel", "Keyboard Shortcuts")
                    stufe: "titel"
                }
                Schrift {
                    width: parent.width
                    visible: wurzel.einzeln
                    text: Sprache.t("Einzeltasten wirken, solange kein Textfeld aktiv ist.", "Single keys work while no text field is active.")
                    stufe: "klein"
                    wrapMode: Text.Wrap
                }
                Repeater {
                    model: wurzel.gruppen
                    Column {
                        id: gr
                        required property var modelData
                        width: spalte.width
                        spacing: 2
                        Item {
                            width: 1
                            height: 10
                        }
                        Schrift {
                            text: gr.modelData[0]
                            stufe: "abschnitt"
                        }
                        Repeater {
                            model: gr.modelData[1]
                            Item {
                                id: zl
                                required property var modelData
                                width: gr.width
                                height: 28
                                Schrift {
                                    anchors.verticalCenter: parent.verticalCenter
                                    width: parent.width - tasten.width - 12
                                    text: zl.modelData[2]
                                }
                                Row {
                                    id: tasten
                                    anchors.right: parent.right
                                    anchors.verticalCenter: parent.verticalCenter
                                    spacing: 6
                                    Repeater {
                                        model: [zl.modelData[0]].concat(wurzel.einzeln && zl.modelData[1] !== "" ? [zl.modelData[1]] : [])
                                        Rectangle {
                                            id: kappe
                                            required property string modelData
                                            width: kt.implicitWidth + 14
                                            height: 22
                                            radius: 6
                                            color: Optik.erhoben
                                            border.width: 1
                                            border.color: Optik.linie
                                            Schrift {
                                                id: kt
                                                anchors.centerIn: parent
                                                text: wurzel.taste(kappe.modelData)
                                                stufe: "klein"
                                                leise: false
                                                font.weight: Font.DemiBold
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
