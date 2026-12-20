import QtQuick
import qs.dienste
import qs.bausteine

// Ort für das Wetter suchen: Vorschläge beim Tippen, Enter nimmt den ersten.
Karte {
    id: wurzel

    property bool abbrechbar: true
    property var treffer: []
    property string hinweis: ""
    signal fertig

    function nimm(p) {
        Wetter.waehle(p);
        fertig();
    }
    Component.onCompleted: if (abbrechbar)
        feld.feld.forceActiveFocus()

    Timer {
        id: warte
        interval: 350
        onTriggered: Wetter.suche(feld.text, l => {
            wurzel.treffer = l ?? [];
            wurzel.hinweis = l === null ? Sprache.t("Keine Verbindung zur Ortssuche", "Can’t reach the place search") : l.length === 0 && feld.text.trim().length > 1 ? Sprache.t("Nichts gefunden", "Nothing found") : "";
        })
    }
    Schrift {
        id: titel
        x: 16
        y: 14
        text: Sprache.t("Ort wählen", "Choose a place")
        groesse: Optik.gross + 3
        font.weight: Font.DemiBold
    }
    Knopf {
        visible: wurzel.abbrechbar
        anchors.right: parent.right
        anchors.rightMargin: 10
        anchors.verticalCenter: titel.verticalCenter
        flach: true
        symbol: "close"
        Accessible.name: Sprache.t("Abbrechen", "Cancel")
        onGedrueckt: wurzel.fertig()
    }
    Suchfeld {
        id: feld
        anchors {
            left: parent.left
            right: parent.right
            top: titel.bottom
            margins: 14
        }
        symbol: "location_on"
        hinweis: Sprache.t("Stadt oder Ort", "City or town")
        onTextChanged: warte.restart()
        // Enter vor den Vorschlägen: den Text so übernehmen, der Dienst sucht selbst.
        onAngenommen: if (wurzel.treffer.length > 0 && !warte.running)
            wurzel.nimm(wurzel.treffer[0]);
        else if (text.trim().length > 1) {
            Einstellungen.setze("wetter.ort", text.trim());
            wurzel.fertig();
        }
    }
    Column {
        anchors {
            left: parent.left
            right: parent.right
            top: feld.bottom
            margins: 8
        }
        Repeater {
            model: wurzel.treffer
            Item {
                id: zeile
                required property var modelData
                required property int index
                width: parent.width
                height: 42
                Rectangle {
                    anchors.fill: parent
                    radius: Math.min(21, Optik.kartenRundung)
                    color: maus.containsMouse ? Optik.beruehrt : zeile.index === 0 ? Optik.erhoben : "transparent"
                }
                Schrift {
                    x: 12
                    y: 5
                    width: parent.width - 24
                    text: zeile.modelData.name
                    font.weight: Font.DemiBold
                }
                Schrift {
                    x: 12
                    y: 22
                    width: parent.width - 24
                    leise: true
                    groesse: Optik.klein
                    text: [zeile.modelData.admin1, zeile.modelData.country].filter(t => t).join(", ")
                }
                MouseArea {
                    id: maus
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: wurzel.nimm(zeile.modelData)
                }
            }
        }
        Schrift {
            x: 12
            visible: wurzel.hinweis !== ""
            text: wurzel.hinweis
            leise: true
        }
    }
    Knopf {
        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            margins: 12
        }
        visible: Wetter.eingetragen !== ""
        symbol: "my_location"
        text: Sprache.t("Stadt der Zeitzone nehmen", "Use the time zone’s city")
        onGedrueckt: {
            Einstellungen.setze("wetter.ort", "");
            wurzel.fertig();
        }
    }
}
