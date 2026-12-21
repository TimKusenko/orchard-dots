import QtQuick
import qs.dienste
import qs.bausteine

// Titel zu einer Liste hinzufügen, neue Liste anlegen oder umbenennen.
Blatt {
    id: wurzel

    property var ids: []
    property var umbenannt: null
    property var listen: []
    breite: 420
    titel: umbenannt ? Sprache.t("Liste umbenennen", "Rename playlist") : Sprache.t("Zu einer Liste", "Add to playlist")

    function zeige(ids) {
        wurzel.ids = ids;
        umbenannt = null;
        name.text = "";
        Bibliothek.rufe("liste", { art: "listen", von: 0, anzahl: 500 }, o => listen = o.zeilen ?? []);
        auf();
    }
    function umbenennen(l) {
        umbenannt = l;
        ids = [];
        name.text = l.name;
        auf();
        name.eingabe.forceActiveFocus();
    }
    function neu() {
        const n = name.text.trim();
        if (umbenannt)
            Bibliothek.tue("liste_aendere", { id: umbenannt.id, name: n }, () => zu());
        else
            Bibliothek.tue("liste_neu", { name: n, titel: wurzel.ids }, () => {
                zu();
                Bibliothek.melde(Sprache.t("Liste angelegt.", "Playlist created."), true);
            });
    }

    Repeater {
        model: wurzel.umbenannt ? [] : wurzel.listen
        Knopf {
            required property var modelData
            width: parent.width
            height: 40
            flach: true
            symbol: "queue_music"
            text: modelData.name + "  ·  " + modelData.anzahl
            onGedrueckt: Bibliothek.tue("liste_aendere", { id: modelData.id, hinzu: wurzel.ids }, () => {
                wurzel.zu();
                Bibliothek.melde(Sprache.t("Hinzugefügt zu „" + modelData.name + "“.", "Added to “" + modelData.name + "”."), true);
            })
        }
    }
    Feld {
        id: name
        width: parent.width
        titel: wurzel.umbenannt ? Sprache.t("Name", "Name") : Sprache.t("Neue Liste", "New playlist")
        symbol: "playlist_add"
        onAngenommen: wurzel.neu()
    }
    Knopf {
        anchors.right: parent.right
        height: 38
        aktiv: true
        text: wurzel.umbenannt ? Sprache.t("Umbenennen", "Rename") : Sprache.t("Anlegen", "Create")
        enabled: name.text.trim() !== ""
        onGedrueckt: wurzel.neu()
    }
}
