import QtQuick
import QtQuick.Controls
import Quickshell
import qs.dienste
import qs.bausteine

// Playlist aus Text: eine Zeile je Titel („Künstler – Titel" oder nur der Titel), eingefügt oder aus einer
// Textdatei. Der Dienst gleicht unscharf mit der Bibliothek ab; was fehlt, steht danach zum Kopieren da.
Blatt {
    id: wurzel

    property var ergebnis: null // { gefunden, fehlt: [], id }

    titel: Sprache.t("Playlist aus Text", "Playlist from text")
    breite: 560
    onVisibleChanged: if (visible) {
        ergebnis = null;
        name.text = "";
        datei.text = "";
        eingabe.text = "";
        eingabe.forceActiveFocus();
    }
    function erstelle() {
        Bibliothek.tue("liste_aus_text", { name: name.text.trim(), text: eingabe.text, datei: datei.text.trim() }, o => {
            ergebnis = o;
            if (o.gefunden > 0)
                Bibliothek.melde(o.gefunden === 1 ? Sprache.t("Playlist mit einem Titel angelegt.", "Playlist with one song created.") : Sprache.t("Playlist mit %1 Titeln angelegt.", "Playlist with %1 songs created.").arg(o.gefunden), true);
        });
    }

    Schrift {
        width: parent.width
        visible: wurzel.ergebnis === null
        text: Sprache.t("Eine Zeile je Titel: „Künstler – Titel“ oder nur der Titel. Nummern, Dateipfade und Zeilen mit # werden übergangen.", "One line per song: “Artist – Title” or just the title. Numbers, file paths and lines starting with # are skipped.")
        leise: true
        wrapMode: Text.Wrap
    }
    Feld {
        id: name
        visible: wurzel.ergebnis === null
        width: parent.width
        titel: Sprache.t("Name der Playlist", "Playlist name")
        hinweis: Sprache.t("Aus Text", "From text")
        symbol: "queue_music"
    }
    Rectangle {
        visible: wurzel.ergebnis === null
        width: parent.width
        height: 190
        radius: Math.min(12, Optik.rundung)
        color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.04)
        border.width: eingabe.activeFocus ? 2 : 1
        border.color: eingabe.activeFocus ? Optik.akzent : Optik.linie
        ScrollView {
            anchors.fill: parent
            anchors.margins: 4
            TextArea {
                id: eingabe
                color: Optik.text
                selectionColor: Qt.alpha(Optik.akzent, 0.4)
                selectedTextColor: Optik.text
                placeholderText: Sprache.t("Künstler – Titel\nTitel\n…", "Artist – Title\nTitle\n…")
                placeholderTextColor: Optik.leise
                font.family: Optik.schrift
                font.pixelSize: Optik.gross
                wrapMode: TextEdit.NoWrap
                background: null
                Accessible.name: Sprache.t("Titel, eine Zeile je Titel", "Songs, one line per song")
            }
        }
    }
    Feld {
        id: datei
        visible: wurzel.ergebnis === null
        width: parent.width
        titel: Sprache.t("Oder aus einer Textdatei (Pfad, z. B. ~/Liste.txt)", "Or from a text file (path, e.g. ~/list.txt)")
        hinweis: "~/…"
        symbol: "description"
        onAngenommen: wurzel.erstelle()
    }
    Knopf {
        visible: wurzel.ergebnis === null
        anchors.right: parent.right
        height: 38
        aktiv: true
        symbol: "playlist_add"
        text: Sprache.t("Abgleichen und anlegen", "Match and create")
        enabled: eingabe.text.trim() !== "" || datei.text.trim() !== ""
        onGedrueckt: wurzel.erstelle()
    }

    // Ergebnis
    Schrift {
        width: parent.width
        visible: wurzel.ergebnis !== null
        text: wurzel.ergebnis === null ? "" : (wurzel.ergebnis.gefunden > 0 ? Sprache.t("%1 Titel gefunden und in die Playlist gelegt.", wurzel.ergebnis.gefunden === 1 ? "%1 song found and added to the playlist." : "%1 songs found and added to the playlist.").arg(wurzel.ergebnis.gefunden) : Sprache.t("Kein Titel aus dem Text ist in deiner Bibliothek.", "None of the songs from the text are in your library.")) + ((wurzel.ergebnis.fehlt ?? []).length > 0 ? " " + Sprache.t("%1 nicht gefunden:", "%1 not found:").arg(wurzel.ergebnis.fehlt.length) : "")
        wrapMode: Text.Wrap
        font.weight: Font.Medium
    }
    Rectangle {
        visible: wurzel.ergebnis !== null && (wurzel.ergebnis.fehlt ?? []).length > 0
        width: parent.width
        height: Math.min(200, fehltText.implicitHeight + 16)
        radius: Math.min(12, Optik.rundung)
        color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.04)
        ScrollView {
            anchors.fill: parent
            anchors.margins: 4
            TextArea {
                id: fehltText
                readOnly: true
                selectByMouse: true
                color: Optik.text
                selectionColor: Qt.alpha(Optik.akzent, 0.4)
                font.family: Optik.schrift
                font.pixelSize: Optik.gross
                text: (wurzel.ergebnis?.fehlt ?? []).join("\n")
                background: null
                Accessible.name: Sprache.t("Nicht gefundene Titel", "Songs not found")
            }
        }
    }
    Row {
        visible: wurzel.ergebnis !== null
        anchors.right: parent.right
        spacing: 8
        Knopf {
            visible: (wurzel.ergebnis?.fehlt ?? []).length > 0
            height: 38
            symbol: "content_copy"
            text: Sprache.t("Liste kopieren", "Copy list")
            onGedrueckt: {
                Quickshell.clipboardText = (wurzel.ergebnis?.fehlt ?? []).join("\n");
                Bibliothek.melde(Sprache.t("In die Zwischenablage kopiert.", "Copied to the clipboard."), true);
            }
        }
        Knopf {
            visible: (wurzel.ergebnis?.id ?? "") !== ""
            height: 38
            aktiv: true
            symbol: "queue_music"
            text: Sprache.t("Playlist öffnen", "Open playlist")
            onGedrueckt: {
                const id = wurzel.ergebnis.id;
                wurzel.zu();
                Ansicht.oeffne("liste", id);
            }
        }
        Knopf {
            visible: (wurzel.ergebnis?.id ?? "") === ""
            height: 38
            text: Sprache.t("Zurück zum Text", "Back to the text")
            onGedrueckt: wurzel.ergebnis = null
        }
    }
}
