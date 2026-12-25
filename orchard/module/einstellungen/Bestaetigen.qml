import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Knopf mit Rückfrage an Ort und Stelle: erster Klick fragt, zweiter tut es. Nach 6 s ohne Antwort zurück.
RowLayout {
    id: wurzel

    property string symbol: ""
    property string text: ""
    property string frage: Sprache.t("Wirklich?", "Are you sure?")
    property string ja: text
    property bool gefahr: true
    property bool fragt: false
    signal bestaetigt

    spacing: 6
    Knopf {
        visible: !wurzel.fragt
        symbol: wurzel.symbol
        text: wurzel.text
        enabled: wurzel.enabled
        onGedrueckt: wurzel.fragt = true
    }
    Schrift {
        visible: wurzel.fragt
        text: wurzel.frage
        leise: true
    }
    Knopf {
        visible: wurzel.fragt
        text: Sprache.t("Abbrechen", "Cancel")
        onGedrueckt: wurzel.fragt = false
    }
    Knopf {
        visible: wurzel.fragt
        text: wurzel.ja
        farbe: wurzel.gefahr ? Optik.warnung : Optik.akzent
        onGedrueckt: {
            wurzel.fragt = false;
            wurzel.bestaetigt();
        }
    }
    Timer {
        running: wurzel.fragt
        interval: 6000
        onTriggered: wurzel.fragt = false
    }
}
