import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine

// Terminal-Profile in den Einstellungen: benannte Fenster mit eigenem Farbschema, eigener Schrift,
// Startordner und Startbefehl. Jedes Profil erscheint als „Terminal – Name“ in Programmen und Suche.
// Gespeichert wird in terminal.profile; die Dateien für kitty schreibt Terminal.qml.
ColumnLayout {
    id: wurzel
    spacing: 8

    readonly property var liste: Array.isArray(Einstellungen.wert("terminal.profile", [])) ? Einstellungen.wert("terminal.profile", []) : []
    property int offen: -1 // aufgeklapptes Profil

    function setze(i, feld, wert) {
        const l = liste.map(p => Object.assign({}, p));
        if (!l[i])
            return;
        l[i][feld] = wert;
        Einstellungen.setze("terminal.profile", l);
    }
    function neu() {
        const l = liste.slice();
        if (l.length >= 12)
            return;
        l.push({ name: Sprache.t("Profil ", "Profile ") + (l.length + 1), farben: "", schrift: "", groesse: 0, ordner: "", befehl: "" });
        Einstellungen.setze("terminal.profile", l);
        offen = l.length - 1;
    }
    function weg(i) {
        const l = liste.slice();
        l.splice(i, 1);
        Einstellungen.setze("terminal.profile", l);
        offen = -1;
    }

    Schrift {
        visible: wurzel.liste.length === 0
        Layout.fillWidth: true
        wrapMode: Text.Wrap
        leise: true
        text: Sprache.t("Noch keine Profile. Zum Beispiel „Server“ mit eigenem Farbschema und dem Befehl ssh, oder „Projekt“ mit Startordner.", "No profiles yet. For example “Server” with its own colour scheme and the ssh command, or “Project” with a start folder.")
    }

    Repeater {
        model: wurzel.liste
        Karte {
            id: karte
            required property var modelData
            required property int index
            readonly property bool auf: wurzel.offen === index
            readonly property var schema: Schema.liste.find(s => s.id === modelData.farben) ?? null
            readonly property var farben: schema ? Schema.seite(schema) : Schema.farben
            Layout.fillWidth: true
            implicitHeight: (auf ? form.implicitHeight + 70 : 56)
            clip: true

            // Kopf: Farbprobe, Name, Öffnen, Aufklappen
            Rectangle {
                x: 12
                y: 12
                width: 32
                height: 32
                radius: 8
                color: karte.farben?.grund ?? "#17181c"
                border.width: 1
                border.color: Optik.linie
                Schrift {
                    anchors.centerIn: parent
                    text: ">_"
                    color: karte.farben?.akzent ?? Optik.akzent
                    font.family: "monospace"
                    font.weight: Font.Bold
                }
            }
            Schrift {
                x: 54
                y: 12
                width: parent.width - 54 - 150
                text: karte.modelData.name || Sprache.t("Ohne Namen", "Unnamed")
                font.weight: Font.DemiBold
                elide: Text.ElideRight
            }
            Schrift {
                x: 54
                y: 30
                width: parent.width - 54 - 150
                leise: true
                groesse: Optik.klein
                elide: Text.ElideRight
                text: [karte.schema ? Sprache.t(karte.schema.de, karte.schema.en) : Sprache.t("Farben wie immer", "Usual colours"), karte.modelData.ordner || "", karte.modelData.befehl || ""].filter(t => t !== "").join(" · ")
            }
            Row {
                anchors.right: parent.right
                anchors.rightMargin: 10
                y: 12
                spacing: 6
                Knopf {
                    height: 32
                    symbol: "open_in_new"
                    text: Sprache.t("Öffnen", "Open")
                    onGedrueckt: Quickshell.execDetached(["orchard-terminal", "profil", String(karte.index + 1)])
                }
                Knopf {
                    height: 32
                    flach: true
                    symbol: karte.auf ? "expand_less" : "expand_more"
                    Accessible.name: Sprache.t("Bearbeiten", "Edit")
                    onGedrueckt: wurzel.offen = karte.auf ? -1 : karte.index
                }
            }

            ColumnLayout {
                id: form
                visible: karte.auf
                x: 12
                y: 58
                width: parent.width - 24
                spacing: 6
                component Feld: ColumnLayout {
                    id: feldWurzel
                    property string titel
                    property string schluessel
                    property string hinweis
                    property string symbol: "edit"
                    Layout.fillWidth: true
                    spacing: 2
                    Schrift {
                        text: feldWurzel.titel
                        leise: true
                        groesse: Optik.klein
                    }
                    Suchfeld {
                        id: sf
                        function merke() {
                            wurzel.setze(karte.index, feldWurzel.schluessel, text.replace(/[\r\n\t]/g, " ").trim().slice(0, 300));
                        }
                        Layout.fillWidth: true
                        height: 36
                        symbol: feldWurzel.symbol
                        hinweis: feldWurzel.hinweis
                        Component.onCompleted: text = String(karte.modelData[feldWurzel.schluessel] ?? "")
                        // Erst beim Verlassen oder Enter speichern, nicht bei jedem Buchstaben.
                        onAngenommen: merke()
                        Connections {
                            target: sf.feld
                            function onActiveFocusChanged() {
                                if (!sf.feld.activeFocus)
                                    sf.merke();
                            }
                        }
                    }
                }
                Feld {
                    titel: Sprache.t("Name", "Name")
                    schluessel: "name"
                    hinweis: Sprache.t("z. B. Server", "e.g. Server")
                }
                Schrift {
                    text: Sprache.t("Farbschema", "Colour scheme")
                    leise: true
                    groesse: Optik.klein
                }
                Flow {
                    Layout.fillWidth: true
                    spacing: 6
                    Repeater {
                        model: [{ id: "", de: "Wie immer", en: "As usual" }].concat(Schema.liste)
                        Knopf {
                            required property var modelData
                            height: 30
                            text: Sprache.t(modelData.de, modelData.en)
                            aktiv: (karte.modelData.farben ?? "") === modelData.id
                            flach: !aktiv
                            onGedrueckt: wurzel.setze(karte.index, "farben", modelData.id)
                        }
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 10
                    Feld {
                        titel: Sprache.t("Schrift (leer: wie immer)", "Font (empty: as usual)")
                        schluessel: "schrift"
                        symbol: "text_fields"
                        hinweis: Einstellungen.wert("terminal.schrift", "monospace")
                    }
                    ColumnLayout {
                        spacing: 2
                        Schrift {
                            text: Sprache.t("Größe", "Size")
                            leise: true
                            groesse: Optik.klein
                        }
                        Row {
                            spacing: 4
                            Knopf {
                                height: 36
                                symbol: "remove"
                                Accessible.name: Sprache.t("Kleiner", "Smaller")
                                onGedrueckt: {
                                    const g = Number(karte.modelData.groesse) || Einstellungen.wert("terminal.schriftGroesse", 12);
                                    wurzel.setze(karte.index, "groesse", Math.max(6, g - 1));
                                }
                            }
                            Schrift {
                                width: 46
                                height: 36
                                horizontalAlignment: Text.AlignHCenter
                                verticalAlignment: Text.AlignVCenter
                                text: Number(karte.modelData.groesse) > 0 ? karte.modelData.groesse + " pt" : Sprache.t("wie immer", "usual")
                                groesse: Optik.klein
                            }
                            Knopf {
                                height: 36
                                symbol: "add"
                                Accessible.name: Sprache.t("Größer", "Larger")
                                onGedrueckt: {
                                    const g = Number(karte.modelData.groesse) || Einstellungen.wert("terminal.schriftGroesse", 12);
                                    wurzel.setze(karte.index, "groesse", Math.min(32, g + 1));
                                }
                            }
                        }
                    }
                }
                Feld {
                    titel: Sprache.t("Startordner (leer: persönlicher Ordner)", "Start folder (empty: home folder)")
                    schluessel: "ordner"
                    symbol: "folder"
                    hinweis: "~/Projekte"
                }
                Feld {
                    titel: Sprache.t("Startbefehl (freiwillig)", "Start command (optional)")
                    schluessel: "befehl"
                    symbol: "terminal"
                    hinweis: Sprache.t("z. B. ssh server oder htop", "e.g. ssh server or htop")
                }
                Schrift {
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    leise: true
                    groesse: Optik.klein
                    text: Sprache.t("Der Befehl läuft in jedem neuen Reiter dieses Profils in zsh oder bash; danach bleibt die Shell offen. Mit „Andere Shell“ wird er nicht ausgeführt.", "The command runs in every new tab of this profile in zsh or bash; the shell stays open afterwards. With “Other shell” it is not run.")
                }
                Knopf {
                    Layout.alignment: Qt.AlignRight
                    height: 32
                    symbol: "delete"
                    text: Sprache.t("Profil löschen", "Delete profile")
                    onGedrueckt: wurzel.weg(karte.index)
                }
            }
        }
    }

    Knopf {
        visible: wurzel.liste.length < 12
        height: 34
        symbol: "add"
        text: Sprache.t("Profil hinzufügen", "Add profile")
        onGedrueckt: wurzel.neu()
    }
}
