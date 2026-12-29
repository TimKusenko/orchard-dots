import QtQuick
import qs.dienste
import qs.bausteine

// Alle Tasten des Spielers auf einen Blick (? oder F1). Klick daneben oder Esc schließt.
Item {
    id: hilfe

    signal zu

    readonly property int sprung: Number(Einstellungen.wert("video.sprung", 10))
    readonly property var gruppen: [
        [Sprache.t("Wiedergabe", "Playback"), [
                [Sprache.t("Leertaste · K", "Space · K"), Sprache.t("Abspielen / Pause", "Play / pause")],
                ["J · L", sprung + Sprache.t(" s zurück / vor", " s back / forward")],
                ["← · →", Sprache.t("5 s zurück / vor", "5 s back / forward")],
                [", · .", Sprache.t("Ein Bild zurück / vor", "One frame back / forward")],
                [Sprache.t("Bild↑ · Bild↓", "PgUp · PgDn"), Sprache.t("Voriges / nächstes Kapitel", "Previous / next chapter")],
                ["0 … 9", Sprache.t("Zu 0 % … 90 % springen", "Jump to 0 % … 90 %")],
                [Sprache.t("Pos1 · Ende", "Home · End"), Sprache.t("Anfang / Ende", "Start / end")],
                ["[ · ] · =", Sprache.t("Langsamer / schneller / normal", "Slower / faster / normal")],
                ["N", Sprache.t("Nächstes Video", "Next video")],
                ["R", Sprache.t("Wiederholen", "Repeat")]]],
        [Sprache.t("Ton und Untertitel", "Sound and subtitles"), [
                ["↑ · ↓", Sprache.t("Lauter / leiser", "Louder / quieter")],
                ["M", Sprache.t("Ton aus / an", "Mute / unmute")],
                ["A", Sprache.t("Nächste Tonspur", "Next audio track")],
                ["C", Sprache.t("Nächste Untertitel", "Next subtitles")],
                ["G · H", Sprache.t("Untertitel früher / später", "Subtitles earlier / later")]]],
        [Sprache.t("Ansicht", "View"), [
                ["F", Sprache.t("Vollbild", "Full screen")],
                ["P", Sprache.t("Bild im Bild", "Picture in picture")],
                ["S", Sprache.t("Standbild sichern", "Save still")],
                ["I", Sprache.t("Informationen", "Information")],
                ["?", Sprache.t("Diese Übersicht", "This overview")],
                ["Esc", Sprache.t("Zurück zur Mediathek", "Back to library")]]]
    ]

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.5)
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onClicked: hilfe.zu()
            onWheel: {}
        }
    }
    Rectangle {
        id: karte
        anchors.centerIn: parent
        width: Math.min(parent.width - 40, 820)
        height: Math.min(parent.height - 40, inhalt.height + 40)
        radius: 20
        color: Qt.rgba(0.08, 0.08, 0.1, 0.94)
        border.width: 1
        border.color: Qt.rgba(1, 1, 1, 0.12)
        clip: true
        MouseArea {
            anchors.fill: parent
        }
        Flickable {
            anchors.fill: parent
            anchors.margins: 20
            contentHeight: inhalt.height
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: inhalt
                width: parent.width
                spacing: 14
                Schrift {
                    stufe: "titel"
                    text: Sprache.t("Tastenkürzel", "Keyboard shortcuts")
                    color: "#ffffff"
                }
                // Zwei Spalten ab genug Breite, sonst untereinander
                Flow {
                    id: fluss
                    width: parent.width
                    spacing: 22
                    readonly property real spalte: width >= 640 ? (width - spacing) / 2 : width
                    Repeater {
                        model: hilfe.gruppen
                        Column {
                            required property var modelData
                            width: fluss.spalte
                            spacing: 4
                            Schrift {
                                stufe: "abschnitt"
                                text: modelData[0]
                                color: Qt.rgba(1, 1, 1, 0.55)
                                bottomPadding: 2
                            }
                            Repeater {
                                model: modelData[1]
                                Item {
                                    required property var modelData
                                    width: fluss.spalte
                                    height: 26
                                    Rectangle {
                                        id: tastenKasten
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: Math.max(28, tastenText.implicitWidth + 14)
                                        height: 22
                                        radius: 6
                                        color: Qt.rgba(1, 1, 1, 0.12)
                                        border.width: 1
                                        border.color: Qt.rgba(1, 1, 1, 0.16)
                                        Schrift {
                                            id: tastenText
                                            anchors.centerIn: parent
                                            stufe: "klein"
                                            font.weight: Font.DemiBold
                                            text: modelData[0]
                                            color: "#ffffff"
                                        }
                                    }
                                    Schrift {
                                        anchors.verticalCenter: parent.verticalCenter
                                        x: 128
                                        width: parent.width - 128
                                        text: modelData[1]
                                        color: Qt.rgba(1, 1, 1, 0.85)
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
