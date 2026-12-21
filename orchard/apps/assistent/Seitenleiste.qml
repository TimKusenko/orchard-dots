import QtQuick
import qs.dienste
import qs.bausteine

// Gespräche und darunter die festen Seiten, als runde Karte wie in den anderen Programmen.
Item {
    id: wurzel

    required property Leitung leitung
    required property Rueckfrage rueckfrage
    property string bereich: "chat"
    property string umbenennen: ""
    // Gespräche mit Zwischenüberschriften: Heute, Gestern, Letzte 7 Tage, Früher.
    readonly property var zeilen: {
        const heute = new Date();
        heute.setHours(0, 0, 0, 0);
        const t = heute.getTime() / 1000, l = [];
        let zuletzt = "";
        for (const g of leitung.gespraeche) {
            const z = g.geaendert ?? 0;
            const k = z >= t ? Sprache.t("Heute", "Today") : z >= t - 86400 ? Sprache.t("Gestern", "Yesterday") : z >= t - 7 * 86400 ? Sprache.t("Letzte 7 Tage", "Last 7 days") : Sprache.t("Früher", "Earlier");
            if (k !== zuletzt)
                l.push({ kopf: k });
            zuletzt = k;
            l.push(g);
        }
        return l;
    }
    signal gewaehlt(string bereich)
    signal gespraechGewaehlt

    Karte {
        anchors {
            fill: parent
            margins: 10
            rightMargin: 0
        }
        radius: Optik.kartenRundung + 2
        Schrift {
            id: kopf
            x: 20
            y: 18
            text: Sprache.t("Assistent", "Assistant")
            groesse: Optik.gross + 5
            font.weight: Font.Bold
        }
        Knopf {
            anchors {
                right: parent.right
                rightMargin: 12
                verticalCenter: kopf.verticalCenter
            }
            symbol: "edit_square"
            Accessible.name: Sprache.t("Neues Gespräch", "New conversation")
            onGedrueckt: {
                wurzel.leitung.neu();
                wurzel.gespraechGewaehlt();
            }
        }
        Suchfeld {
            id: suche
            anchors {
                top: kopf.bottom
                left: parent.left
                right: parent.right
                margins: 12
                topMargin: 16
            }
            hinweis: Sprache.t("Gespräche suchen", "Search conversations")
            onTextChanged: warte.restart()
            feld.Keys.onEscapePressed: text = ""
        }
        Timer {
            id: warte
            interval: 250
            onTriggered: {
                wurzel.leitung.suchtext = suche.text;
                wurzel.leitung.ladeGespraeche();
            }
        }
        ListView {
            id: liste
            anchors {
                top: suche.bottom
                left: parent.left
                right: parent.right
                bottom: fuss.top
                margins: 8
            }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: wurzel.zeilen
            delegate: Item {
                id: eintrag
                required property var modelData
                readonly property bool istKopf: modelData.kopf !== undefined
                readonly property bool an: wurzel.bereich === "chat" && wurzel.leitung.aktuell === modelData.id
                readonly property bool bearbeitet: wurzel.umbenennen === modelData.id
                width: ListView.view.width
                height: istKopf ? 30 : 38
                Schrift {
                    visible: eintrag.istKopf
                    x: 12
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 5
                    text: eintrag.modelData.kopf ?? ""
                    leise: true
                    groesse: Optik.klein
                }
                Reiter {
                    anchors.fill: parent
                    visible: !eintrag.bearbeitet && !eintrag.istKopf
                    symbol: wurzel.leitung.laeuft && wurzel.leitung.lauf === eintrag.modelData.id ? "more_horiz" : eintrag.modelData.vertraulich ? "lock" : "chat_bubble"
                    text: eintrag.modelData.titel ?? ""
                    zusatz: ueber.hovered || eintrag.an ? "           " : ""
                    an: eintrag.an
                    onGewaehlt: {
                        wurzel.leitung.oeffne(eintrag.modelData.id);
                        wurzel.gespraechGewaehlt();
                    }
                    HoverHandler {
                        id: ueber
                    }
                }
                Row {
                    anchors {
                        right: parent.right
                        rightMargin: 6
                        verticalCenter: parent.verticalCenter
                    }
                    visible: !eintrag.istKopf && !eintrag.bearbeitet && (ueber.hovered || eintrag.an)
                    Repeater {
                        model: [["edit", Sprache.t("Umbenennen", "Rename")], ["delete", Sprache.t("Löschen", "Delete")]]
                        Item {
                            id: klein
                            required property var modelData
                            width: 26
                            height: 26
                            activeFocusOnTab: true
                            Accessible.role: Accessible.Button
                            Accessible.name: modelData[1]
                            Accessible.onPressAction: los()
                            Keys.onReturnPressed: los()
                            Keys.onSpacePressed: los()
                            function los() {
                                if (modelData[0] === "edit") {
                                    wurzel.umbenennen = eintrag.modelData.id;
                                    return;
                                }
                                const id = eintrag.modelData.id;
                                wurzel.rueckfrage.frage(Sprache.t("Gespräch löschen?", "Delete conversation?"), "„" + eintrag.modelData.titel + "“\n" + Sprache.t("Das lässt sich nicht rückgängig machen.", "This cannot be undone."), Sprache.t("Löschen", "Delete"), true, () => wurzel.leitung.loesche(id));
                            }
                            Rectangle {
                                anchors.fill: parent
                                radius: 8
                                color: zeiger.containsMouse ? Optik.beruehrt : "transparent"
                                border.width: klein.activeFocus ? 2 : 0
                                border.color: Optik.text
                            }
                            Symbol {
                                anchors.centerIn: parent
                                name: klein.modelData[0]
                                groesse: 16
                                color: eintrag.an ? Optik.aufAkzent : Optik.text
                            }
                            MouseArea {
                                id: zeiger
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: klein.los()
                            }
                        }
                    }
                }
                Loader {
                    anchors.fill: parent
                    anchors.margins: 2
                    active: eintrag.bearbeitet
                    sourceComponent: Suchfeld {
                        symbol: "edit"
                        text: eintrag.modelData.titel ?? ""
                        Component.onCompleted: {
                            feld.forceActiveFocus();
                            feld.selectAll();
                        }
                        onAngenommen: {
                            if (text.trim() !== "")
                                wurzel.leitung.aendere(eintrag.modelData.id, { titel: text });
                            wurzel.umbenennen = "";
                        }
                        feld.Keys.onEscapePressed: wurzel.umbenennen = ""
                        feld.onActiveFocusChanged: if (!feld.activeFocus)
                            wurzel.umbenennen = ""
                    }
                }
            }
            Schrift {
                width: parent.width - 24
                x: 12
                y: 8
                visible: liste.count === 0
                leise: true
                wrapMode: Text.Wrap
                text: suche.text !== "" ? Sprache.t("Nichts gefunden", "Nothing found") : Sprache.t("Deine Gespräche erscheinen hier.", "Your conversations appear here.")
            }
        }
        Column {
            id: fuss
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: 8
            }
            Rectangle {
                width: parent.width
                height: 1
                color: Optik.linie
            }
            Repeater {
                model: [["lage", "monitor_heart", Sprache.t("Lage", "Status")], ["protokoll", "receipt_long", Sprache.t("Protokoll", "Activity log")], ["anbieter", "tune", Sprache.t("Anbieter und Rechte", "Providers and permissions")]]
                Reiter {
                    required property var modelData
                    width: fuss.width
                    symbol: modelData[1]
                    text: modelData[2]
                    an: wurzel.bereich === modelData[0]
                    onGewaehlt: wurzel.gewaehlt(modelData[0])
                }
            }
        }
    }
}
