import QtQuick
import qs.dienste
import qs.bausteine

// Internetradio per Adresse.
Blatt {
    id: wurzel
    titel: Sprache.t("Radiosender hinzufügen", "Add a radio station")
    breite: 460
    onVisibleChanged: if (visible) {
        name.text = "";
        adresse.text = "";
        adresse.eingabe.forceActiveFocus();
    }
    function speichere() {
        Bibliothek.tue("quelle_speichere", { art: "radio", name: name.text.trim(), adresse: adresse.text.trim() }, () => {
            zu();
            Ansicht.waehle("radio");
        });
    }
    Feld {
        id: adresse
        width: parent.width
        titel: Sprache.t("Adresse des Streams", "Stream address")
        hinweis: "https://…"
        symbol: "link"
        onAngenommen: name.eingabe.forceActiveFocus()
    }
    Feld {
        id: name
        width: parent.width
        titel: Sprache.t("Name", "Name")
        symbol: "label"
        onAngenommen: wurzel.speichere()
    }
    Knopf {
        anchors.right: parent.right
        height: 38
        aktiv: true
        text: Sprache.t("Hinzufügen", "Add")
        enabled: adresse.text.trim() !== ""
        onGedrueckt: wurzel.speichere()
    }
}
