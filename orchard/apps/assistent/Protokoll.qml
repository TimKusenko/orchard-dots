import QtQuick
import qs.dienste
import qs.bausteine

// Jede Werkzeugnutzung des Assistenten, neueste zuerst.
Item {
    id: wurzel

    property var eintraege: []
    readonly property var worte: ({
            frei: Sprache.t("nur gelesen", "read only"),
            ja: Sprache.t("von dir erlaubt", "allowed by you"),
            nein: Sprache.t("von dir abgelehnt", "declined by you"),
            gesperrt: Sprache.t("gesperrt", "blocked"),
            "keine Antwort": Sprache.t("keine Antwort", "no answer")
        })
    Component.onCompleted: ruf.rufe(["orchard-ki", "protokoll"])

    Ruf {
        id: ruf
        onZeile: o => wurzel.eintraege = o.protokoll
    }
    Schrift {
        // Der Titel steht in der Werkzeugleiste des Fensters.
        id: kopf
        x: 24
        y: 0
        height: 0
        visible: false
        text: Sprache.t("Protokoll", "Activity log")
        groesse: Optik.gross + 9
        font.weight: Font.Bold
    }
    Schrift {
        id: unter
        anchors {
            left: kopf.left
            right: parent.right
            rightMargin: 24
            top: kopf.bottom
            topMargin: 4
        }
        leise: true
        text: Sprache.t("Was der Assistent benutzt hat und wer es erlaubt hat. Inhalte stehen hier nicht.", "What the assistant used and who allowed it. No contents are stored here.")
    }
    Knopf {
        anchors {
            right: parent.right
            rightMargin: 24
            top: parent.top
        }
        symbol: "refresh"
        Accessible.name: Sprache.t("Neu laden", "Reload")
        onGedrueckt: ruf.rufe(["orchard-ki", "protokoll"])
    }
    ListView {
        id: liste
        anchors {
            top: unter.bottom
            topMargin: 16
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            leftMargin: 24
            rightMargin: 24
        }
        clip: true
        spacing: 4
        boundsBehavior: Flickable.StopAtBounds
        model: wurzel.eintraege
        delegate: Karte {
            id: karte
            required property var modelData
            readonly property string erlaubt: modelData.erlaubt ?? ""
            width: ListView.view.width
            height: 50
            Symbol {
                x: 12
                height: parent.height
                name: karte.erlaubt === "frei" ? "visibility" : karte.erlaubt === "ja" ? "check_circle" : karte.erlaubt === "gesperrt" ? "lock" : "block"
                color: karte.erlaubt === "ja" ? (karte.modelData.ok ? Optik.gut : Optik.warnung) : Optik.leise
            }
            Column {
                anchors.verticalCenter: parent.verticalCenter
                x: 44
                width: parent.width - 44 - rechts.width - 24
                Schrift {
                    width: parent.width
                    text: Werkzeuge.name(karte.modelData.werkzeug ?? "")
                    font.weight: Font.DemiBold
                }
                Schrift {
                    width: parent.width
                    visible: text !== ""
                    text: karte.modelData.was ?? ""
                    groesse: Optik.klein
                    font.family: "JetBrainsMono Nerd Font"
                    leise: true
                }
            }
            Column {
                id: rechts
                anchors {
                    right: parent.right
                    rightMargin: 12
                    verticalCenter: parent.verticalCenter
                }
                Schrift {
                    anchors.right: parent.right
                    text: wurzel.worte[karte.erlaubt] ?? karte.erlaubt
                    groesse: Optik.klein
                }
                Schrift {
                    anchors.right: parent.right
                    text: (karte.modelData.anbieter ?? "") + " · " + new Date((karte.modelData.zeit ?? 0) * 1000).toLocaleString(Sprache.gebiet, "d. MMM HH:mm")
                    groesse: Optik.klein
                    leise: true
                }
            }
        }
    }
    Schrift {
        anchors.centerIn: liste
        visible: liste.count === 0 && !ruf.laeuft
        leise: true
        text: Sprache.t("Der Assistent hat noch kein Werkzeug benutzt.", "The assistant has not used any tool yet.")
    }
}
