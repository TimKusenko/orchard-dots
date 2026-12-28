import QtQuick
import qs.dienste
import qs.bausteine

// Fragt einen Namen ab. frage("Umbenennen", "alt.txt", "Umbenennen", name => …)
Blatt {
    id: wurzel

    property string knopf: ""
    property string vorher: ""
    property var dann: null
    readonly property string text: feld.text
    readonly property bool geht: text.trim() !== "" && text !== "." && text !== ".." && text.indexOf("/") < 0

    function frage(t, name, beschriftung, aktion, markiert) {
        titel = t;
        knopf = beschriftung;
        dann = aktion;
        feld.text = name;
        vorher = feld.text;
        auf();
        feld.feld.forceActiveFocus();
        feld.feld.select(0, markiert ?? name.length);
    }
    function fertig() {
        if (!geht)
            return;
        const f = dann, t = text;
        zu();
        f(t, t === vorher);
    }

    Suchfeld {
        id: feld
        width: parent.width
        symbol: "edit"
        hinweis: Sprache.t("Name", "Name")
        onAngenommen: wurzel.fertig()
    }
    Schrift {
        visible: feld.text !== "" && !wurzel.geht
        color: Optik.warnung
        stufe: "klein"
        leise: false
        text: Sprache.t("Dieser Name geht nicht. „/“ ist nicht erlaubt.", "This name is not possible. “/” is not allowed.")
    }
    Row {
        anchors.right: parent.right
        spacing: 8
        Knopf {
            text: Sprache.t("Abbrechen", "Cancel")
            onGedrueckt: wurzel.zu()
        }
        Knopf {
            text: wurzel.knopf
            aktiv: true
            enabled: wurzel.geht
            onGedrueckt: wurzel.fertig()
        }
    }
}
