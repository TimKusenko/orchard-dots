import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Assistent → Agent: alles, was den Assistenten zum Agenten macht, an einem Ort und ohne Terminal.
// Motor (welcher Agent denkt), Tagesbriefing und geplante Aufträge, Skills und Plugins, Gemerktes, Stimme.
// Gelesen wird beim Öffnen und nach jeder Aktion; kein Zeitgeber.
Flickable {
    id: wurzel

    property var erweiterungen: []
    property var aufgaben: []
    property var inhalt: [] // gezeigte Dateien einer Erweiterung vor dem Einschalten
    property string gezeigt: "" // "art/name"
    property string meldung: ""
    readonly property var briefing: aufgaben.find(a => a.id === "briefing") ?? null

    contentHeight: spalte.implicitHeight + 48
    clip: true
    boundsBehavior: Flickable.StopAtBounds
    Component.onCompleted: {
        ruf.rufe(["orchard-ki", "erweiterungen"]);
        ruf.rufe(["orchard-ki", "briefing-plan", "zustand"]);
    }

    Ruf {
        id: ruf
        reihe: true
        onZeile: o => {
            if (o.erweiterungen)
                wurzel.erweiterungen = o.erweiterungen;
            else if (o.aufgaben)
                wurzel.aufgaben = o.aufgaben;
            else if (o.inhalt)
                wurzel.inhalt = o.inhalt;
            else if (o.geholt) {
                wurzel.gezeigt = o.geholt.art + "/" + o.geholt.name;
                wurzel.meldung = Sprache.t("Geladen, aber noch aus. Sieh dir den Inhalt an und schalte es erst dann ein.", "Fetched, but still off. Look at the content and only then turn it on.");
                ruf.rufe(["orchard-ki", "erweiterungen"]);
            }
        }
        onFertig: (code, text) => {
            if (code !== 0)
                wurzel.meldung = text || Sprache.t("Das hat nicht geklappt.", "That did not work.");
        }
    }

    ColumnLayout {
        id: spalte
        x: 24
        y: 24
        width: wurzel.width - 48
        spacing: 14

        Schrift {
            text: Sprache.t("Agent", "Agent")
            groesse: Optik.gross + 9
            font.weight: Font.Bold
        }
        Schrift {
            Layout.fillWidth: true
            text: Sprache.t("Hier richtest du ein, wie der Assistent denkt, was er von selbst tut und was er dazulernt.", "Set up how the assistant thinks, what it does on its own and what it learns.")
            leise: true
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }

        // ── Motor ──
        Ueberschrift {
            text: Sprache.t("Motor", "Engine")
        }
        Loader {
            Layout.fillWidth: true
            source: "Motoren.qml"
        }

        // ── Von selbst ──
        Ueberschrift {
            text: Sprache.t("Von selbst", "On its own")
        }
        Karte {
            Layout.fillWidth: true
            implicitHeight: briefingZeile.implicitHeight + 28
            RowLayout {
                id: briefingZeile
                x: 16
                y: 14
                width: parent.width - 32
                spacing: 12
                Symbol {
                    name: "wb_sunny"
                    groesse: 24
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Schrift {
                        text: Sprache.t("Tagesbriefing", "Daily briefing")
                        font.weight: Font.DemiBold
                    }
                    Schrift {
                        Layout.fillWidth: true
                        text: Sprache.t("Jeden Morgen Termine, Mails, Wetter, Laptop und Tipps – als Mitteilung und als Gespräch.", "Every morning events, mails, weather, laptop and tips – as a notification and a conversation.")
                        leise: true
                        groesse: Optik.klein
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                    }
                }
                Suchfeld {
                    id: zeit
                    Layout.preferredWidth: 90
                    symbol: "schedule"
                    loeschbar: false
                    text: wurzel.briefing?.zeit ?? "07:30"
                    onAngenommen: if (wurzel.briefing !== null)
                        ruf.rufe(["orchard-ki", "briefing-plan", "an", text]);
                }
                Schalter {
                    name: Sprache.t("Tagesbriefing", "Daily briefing")
                    an: wurzel.briefing !== null
                    onUmgeschaltet: neu => ruf.rufe(["orchard-ki", "briefing-plan", neu ? "an" : "aus", zeit.text])
                }
            }
        }
        Repeater {
            model: wurzel.aufgaben.filter(a => a.id !== "briefing")
            Karte {
                id: auftrag
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: 56
                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 16
                    anchors.rightMargin: 8
                    Symbol {
                        name: "event_repeat"
                    }
                    Schrift {
                        Layout.fillWidth: true
                        text: auftrag.modelData.zeit + "  " + auftrag.modelData.name
                    }
                    Knopf {
                        flach: true
                        symbol: "delete"
                        Accessible.name: Sprache.t("Auftrag löschen", "Delete task")
                        onGedrueckt: ruf.rufe(["orchard-ki", "briefing-plan", "loesche", auftrag.modelData.id])
                    }
                }
            }
        }
        Schrift {
            Layout.fillWidth: true
            text: Sprache.t("Weitere Aufträge legst du im Gespräch an, z. B. „Fass mir jeden Freitag um 16 Uhr die Woche zusammen.“ Im Hintergrund nutzt der Agent nur lesende Werkzeuge.", "Add more tasks in the chat, e.g. “Summarise my week every Friday at 4 pm.” In the background the agent only uses reading tools.")
            leise: true
            groesse: Optik.klein
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }

        // ── Erweiterungen ──
        Ueberschrift {
            text: Sprache.t("Skills und Plugins", "Skills and plugins")
        }
        Schrift {
            Layout.fillWidth: true
            text: Sprache.t("Skills sind Anleitungen (SKILL.md), Plugins eigene Werkzeuge (Skript oder MCP-Server). Der Assistent kann beides auf Wunsch selbst bauen. Neues bleibt aus, bis du es angesehen und eingeschaltet hast; ändert es sich danach, ist es wieder aus.", "Skills are instructions (SKILL.md), plugins are your own tools (script or MCP server). The assistant can build both on request. New ones stay off until you have looked at them and turned them on; if they change afterwards, they are off again.")
            leise: true
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        Repeater {
            model: wurzel.erweiterungen
            Karte {
                id: erw
                required property var modelData
                readonly property string schluessel: modelData.art + "/" + modelData.name
                Layout.fillWidth: true
                implicitHeight: erwSpalte.implicitHeight + 24
                ColumnLayout {
                    id: erwSpalte
                    x: 16
                    y: 12
                    width: parent.width - 32
                    spacing: 6
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 10
                        Symbol {
                            name: erw.modelData.art === "skills" ? "menu_book" : "extension"
                            groesse: 22
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Schrift {
                                text: erw.modelData.name + (erw.modelData.geaendert ? Sprache.t("  · verändert, bitte neu prüfen", "  · changed, please check again") : "")
                                font.weight: Font.DemiBold
                            }
                            Schrift {
                                Layout.fillWidth: true
                                text: erw.modelData.beschreibung + (erw.modelData.rechte.length > 0 ? Sprache.t("  · Rechte: ", "  · Permissions: ") + erw.modelData.rechte.join(", ") : "") + (erw.modelData.quelle && erw.modelData.quelle !== "eigen" && erw.modelData.quelle !== "assistent" ? Sprache.t("  · fremde Quelle", "  · foreign source") : "")
                                leise: true
                                groesse: Optik.klein
                                wrapMode: Text.Wrap
                                elide: Text.ElideNone
                            }
                        }
                        Knopf {
                            flach: true
                            symbol: wurzel.gezeigt === erw.schluessel ? "visibility_off" : "visibility"
                            Accessible.name: Sprache.t("Inhalt ansehen", "View content")
                            onGedrueckt: {
                                if (wurzel.gezeigt === erw.schluessel) {
                                    wurzel.gezeigt = "";
                                    return;
                                }
                                wurzel.gezeigt = erw.schluessel;
                                wurzel.inhalt = [];
                                ruf.rufe(["orchard-ki", "erweiterung", "zeige", erw.modelData.art, erw.modelData.name]);
                            }
                        }
                        Knopf {
                            flach: true
                            symbol: "delete"
                            Accessible.name: Sprache.t("Entfernen", "Remove")
                            onGedrueckt: ruf.rufe(["orchard-ki", "erweiterung", "entferne", erw.modelData.art, erw.modelData.name])
                        }
                        Schalter {
                            name: erw.modelData.name
                            an: erw.modelData.aktiv
                            // Einschalten erst, nachdem der Inhalt einmal gezeigt wurde.
                            enabled: erw.modelData.aktiv || wurzel.gezeigt === erw.schluessel
                            onUmgeschaltet: neu => ruf.rufe(["orchard-ki", "erweiterung", neu ? "an" : "aus", erw.modelData.art, erw.modelData.name])
                        }
                    }
                    Repeater {
                        model: wurzel.gezeigt === erw.schluessel ? wurzel.inhalt : []
                        Column {
                            id: dateiBlock
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: 4
                            Schrift {
                                text: dateiBlock.modelData.datei
                                groesse: Optik.klein
                                font.weight: Font.DemiBold
                            }
                            Rectangle {
                                width: erwSpalte.width
                                height: Math.min(260, code.implicitHeight + 16)
                                radius: 8
                                color: Optik.erhoben
                                clip: true
                                Flickable {
                                    anchors.fill: parent
                                    anchors.margins: 8
                                    contentHeight: code.implicitHeight
                                    clip: true
                                    TextEdit {
                                        id: code
                                        width: parent.width
                                        text: dateiBlock.modelData.inhalt.slice(0, 20000)
                                        textFormat: TextEdit.PlainText
                                        readOnly: true
                                        selectByMouse: true
                                        wrapMode: TextEdit.WrapAnywhere
                                        color: Optik.text
                                        font.family: Optik.schriftFest
                                        font.pixelSize: Optik.klein
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Suchfeld {
                id: quelle
                Layout.fillWidth: true
                symbol: "add"
                hinweis: Sprache.t("Ordner oder https-Git-Adresse eines Skills/Plugins", "Folder or https Git address of a skill/plugin")
                onAngenommen: holen.gedrueckt()
            }
            Knopf {
                id: holen
                text: Sprache.t("Hinzufügen", "Add")
                enabled: quelle.text.trim() !== ""
                onGedrueckt: {
                    wurzel.meldung = "";
                    ruf.rufe(["orchard-ki", "erweiterung-hole"], JSON.stringify({ quelle: quelle.text.trim() }));
                    quelle.text = "";
                }
            }
        }
        Schrift {
            Layout.fillWidth: true
            visible: wurzel.meldung !== ""
            text: wurzel.meldung
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            color: Optik.akzent
        }

        // ── Gemerktes ──
        Ueberschrift {
            text: Sprache.t("Gemerktes", "Remembered")
        }
        Gedaechtnis {
            Layout.fillWidth: true
        }

        // ── Stimme ──
        Ueberschrift {
            text: Sprache.t("Stimme", "Voice")
        }
        Loader {
            Layout.fillWidth: true
            source: "Stimme.qml"
        }
    }

    component Ueberschrift: Schrift {
        Layout.topMargin: 10
        groesse: Optik.gross + 3
        font.weight: Font.Bold
    }
}
