import QtQuick
import qs.dienste
import qs.bausteine

// Internetradio per Adresse – neu anlegen oder einen Sender ändern (bearbeite(sender)).
Blatt {
    id: wurzel
    property var sender: null // beim Ändern: { id: "radio:<n>", name, adresse }
    titel: sender ? Sprache.t("Sender ändern", "Edit station") : Sprache.t("Radiosender hinzufügen", "Add a radio station")
    breite: 460
    onVisibleChanged: if (visible) {
        name.text = sender?.name ?? "";
        adresse.text = sender?.adresse ?? "";
        adresse.eingabe.forceActiveFocus();
    } else
        sender = null
    function bearbeite(s) {
        sender = s;
        auf();
    }
    function speichere() {
        Bibliothek.tue("quelle_speichere", { art: "radio", id: sender?.id ?? "", name: name.text.trim(), adresse: adresse.text.trim() }, () => {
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
        text: wurzel.sender ? Sprache.t("Sichern", "Save") : Sprache.t("Hinzufügen", "Add")
        enabled: adresse.text.trim() !== ""
        onGedrueckt: wurzel.speichere()
    }
}
