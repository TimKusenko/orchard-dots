import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine

// Einstellungen → Standard-Apps: womit Links, Ordner, Texte, Bilder, PDFs, Musik und Videos öffnen.
// Geschrieben wird ~/.config/mimeapps.list (über orchard-system), wie es alle Programme lesen.
ColumnLayout {
    id: wurzel

    property var arten: []
    property string offen: ""
    readonly property var namen: ({
            browser: ["Internet", "Web browser", "public"],
            mail: ["E-Mail", "Email", "mail"],
            dateien: ["Ordner", "Folders", "folder"],
            text: ["Textdateien", "Text files", "description"],
            bilder: ["Bilder", "Pictures", "image"],
            pdf: ["PDF-Dokumente", "PDF documents", "picture_as_pdf"],
            musik: ["Musik", "Music", "music_note"],
            video: ["Videos", "Videos", "movie"]
        })
    spacing: 2

    function lies() {
        abfrage.running = true;
    }
    Component.onCompleted: lies()
    Process {
        id: abfrage
        command: ["orchard-system", "standard"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    wurzel.arten = JSON.parse(text);
                } catch (e) {}
            }
        }
    }
    Process {
        id: setzen
        onExited: wurzel.lies()
    }

    Schrift {
        visible: wurzel.arten.length === 0
        leise: true
        text: Sprache.t("Lese Programme …", "Reading apps …")
    }
    Repeater {
        model: wurzel.arten
        ColumnLayout {
            id: art
            required property var modelData
            readonly property var n: wurzel.namen[modelData.art] ?? [modelData.art, modelData.art, "apps"]
            readonly property var jetzt: modelData.wahl.find(w => w.id === modelData.jetzt)
            Layout.fillWidth: true
            spacing: 2
            Zeile {
                klickbar: art.modelData.wahl.length > 0
                symbol: art.n[2]
                titel: Sprache.t(art.n[0], art.n[1])
                zeile: art.modelData.wahl.length === 0 ? Sprache.t("Kein passendes Programm installiert", "No suitable app installed") : art.jetzt ? art.jetzt.name : art.modelData.jetzt !== "" ? art.modelData.jetzt.replace(/\.desktop$/, "") : Sprache.t("Nicht festgelegt", "Not set")
                onGewaehlt: wurzel.offen = wurzel.offen === art.modelData.art ? "" : art.modelData.art
                Schrift {
                    visible: art.modelData.wahl.length > 1
                    leise: true
                    groesse: Optik.klein
                    text: art.modelData.wahl.length + Sprache.t(" zur Wahl", " to choose")
                }
                Symbol {
                    visible: art.modelData.wahl.length > 0
                    name: wurzel.offen === art.modelData.art ? "expand_less" : "chevron_right"
                    color: Optik.leise
                }
            }
            Flow {
                visible: wurzel.offen === art.modelData.art
                Layout.fillWidth: true
                Layout.leftMargin: 44
                Layout.bottomMargin: 8
                spacing: 6
                Repeater {
                    model: art.modelData.wahl
                    Knopf {
                        required property var modelData
                        text: modelData.name
                        aktiv: modelData.id === art.modelData.jetzt
                        onGedrueckt: {
                            if (setzen.running)
                                return;
                            setzen.command = ["orchard-system", "standard-setze", art.modelData.art, modelData.id];
                            setzen.running = true;
                            wurzel.offen = "";
                        }
                    }
                }
            }
        }
    }
}
