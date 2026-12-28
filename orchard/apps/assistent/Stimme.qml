import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Assistent → Agent → Stimme: Antworten vorlesen. Lokal mit Piper oder über einen
// OpenAI-kompatiblen Sprach-Server auf einem anderen Rechner (/v1/audio/speech). Test-Knopf spricht einen Satz.
ColumnLayout {
    id: wurzel

    readonly property string art: Einstellungen.wert("assistent.stimme", "aus")
    property string meldung: ""
    property bool gut: false

    spacing: 10

    Ruf {
        id: probe
        onZeile: o => {
            if (o.gesprochen) {
                wurzel.gut = true;
                wurzel.meldung = Sprache.t("Hat geklappt.", "That worked.");
            } else if (o.fehler) {
                wurzel.gut = false;
                wurzel.meldung = Sprache.t(o.fehler, o.error ?? o.fehler);
            }
        }
        onFertig: (code, text) => {
            if (code !== 0 && wurzel.meldung === "")
                wurzel.meldung = text || Sprache.t("Das hat nicht geklappt.", "That did not work.");
        }
    }

    Flow {
        Layout.fillWidth: true
        spacing: 8
        Repeater {
            model: [["aus", Sprache.t("Aus", "Off"), "volume_off"], ["lokal", Sprache.t("Lokal (Piper)", "Local (Piper)"), "computer"], ["entfernt", Sprache.t("Anderer Rechner", "Other computer"), "lan"]]
            Knopf {
                required property var modelData
                text: modelData[1]
                symbol: modelData[2]
                aktiv: wurzel.art === modelData[0]
                onGedrueckt: {
                    wurzel.meldung = "";
                    Einstellungen.setze("assistent.stimme", modelData[0]);
                }
            }
        }
    }
    Schrift {
        Layout.fillWidth: true
        text: wurzel.art === "lokal" ? Sprache.t("Piper läuft auf diesem Rechner und braucht kurz ~100 MB. Stimme (.onnx mit .onnx.json) nach ~/.local/share/orchard/stimmen/ legen und den Namen ohne Endung eintragen.", "Piper runs on this computer and briefly needs ~100 MB. Put a voice (.onnx with .onnx.json) into ~/.local/share/orchard/stimmen/ and enter its name without the extension.") : wurzel.art === "entfernt" ? Sprache.t("Ein Sprach-Server auf einem stärkeren Rechner, der /v1/audio/speech wie OpenAI anbietet. Ein Schlüssel ist optional (Schlüsselspeicher: ki-stimme). Dieser Rechner spielt nur ab.", "A speech server on a stronger computer offering /v1/audio/speech like OpenAI. A key is optional (key store: ki-stimme). This computer only plays it back.") : Sprache.t("Aus: Antworten werden nur angezeigt.", "Off: answers are only shown.")
        leise: true
        groesse: Optik.klein
        wrapMode: Text.Wrap
        elide: Text.ElideNone
    }
    Repeater {
        model: wurzel.art === "entfernt" ? [["assistent.stimmeAdresse", Sprache.t("Adresse, z. B. http://192.0.2.10:8880/v1", "Address, e.g. http://192.0.2.10:8880/v1"), "link"], ["assistent.stimmeModell", Sprache.t("Modell (leer = tts-1)", "Model (empty = tts-1)"), "graphic_eq"], ["assistent.stimmeName", Sprache.t("Stimme (leer = alloy)", "Voice (empty = alloy)"), "record_voice_over"]] : wurzel.art === "lokal" ? [["assistent.stimmeName", Sprache.t("Name der Piper-Stimme", "Piper voice name"), "record_voice_over"]] : []
        Suchfeld {
            required property var modelData
            Layout.fillWidth: true
            text: Einstellungen.wert(modelData[0], "")
            hinweis: modelData[1]
            symbol: modelData[2]
            onAngenommen: Einstellungen.setze(modelData[0], text.trim())
        }
    }
    RowLayout {
        visible: wurzel.art !== "aus"
        spacing: 10
        Knopf {
            text: probe.laeuft ? Sprache.t("Spricht …", "Speaking …") : Sprache.t("Testen", "Test")
            symbol: "play_arrow"
            enabled: !probe.laeuft
            onGedrueckt: {
                wurzel.meldung = "";
                probe.rufe(["orchard-ki", "sprich"], Sprache.t("Hallo, ich bin dein Orchard-Assistent.", "Hello, I am your Orchard assistant."));
            }
        }
        Schrift {
            Layout.fillWidth: true
            visible: wurzel.meldung !== ""
            text: wurzel.meldung
            color: wurzel.gut ? Optik.text : Optik.warnung
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
    }
}
