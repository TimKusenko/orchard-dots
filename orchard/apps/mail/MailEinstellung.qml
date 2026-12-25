import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine

// Einstellungen → Programme → Mail: die eingerichteten Konten (aus konten.json, ohne Passwörter) und ein Knopf,
// der die Kontoeinrichtung in der Mail-App öffnet.
Item {
    id: wurzel

    readonly property var konten: {
        try {
            const k = JSON.parse(datei.text());
            return Array.isArray(k) ? k : [];
        } catch (e) {
            return [];
        }
    }
    implicitHeight: spalte.height

    FileView {
        id: datei
        path: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/orchard/mail/konten.json"
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
    }
    Column {
        id: spalte
        width: parent.width
        spacing: 8
        Repeater {
            model: wurzel.konten
            Row {
                required property var modelData
                spacing: 10
                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 10
                    height: 10
                    radius: 5
                    color: modelData.farbe ?? Optik.akzent
                }
                Schrift {
                    text: (modelData.name ?? "") + "  ·  " + (modelData.adresse ?? "")
                }
            }
        }
        Schrift {
            visible: wurzel.konten.length === 0
            text: Sprache.t("Noch kein Konto eingerichtet.", "No account set up yet.")
            leise: true
        }
        Knopf {
            symbol: "manage_accounts"
            text: wurzel.konten.length === 0 ? Sprache.t("Konto einrichten …", "Set up an account …") : Sprache.t("Konto hinzufügen …", "Add an account …")
            onGedrueckt: Quickshell.execDetached(["orchard-app", "mail", "konten"])
        }
    }
}
