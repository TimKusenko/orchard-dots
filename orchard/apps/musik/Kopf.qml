import QtQuick
import qs.dienste
import qs.bausteine

// Kopf einer Seite: links die Anzahl, rechts Knöpfe (Sortierung u. Ä.). Der Seitentitel steht in der
// Werkzeugleiste des Fensters; nur Abschnitte innerhalb einer Seite (seitenTitel: false) zeigen ihn hier.
Item {
    id: wurzel

    property string titel: ""
    property string zusatz: ""
    property bool seitenTitel: true
    default property alias rechts: reihe.data

    height: !wurzel.seitenTitel ? 52 : wurzel.zusatz !== "" || reihe.children.length > 0 ? 40 : 0
    Schrift {
        id: name
        visible: !wurzel.seitenTitel
        width: visible ? implicitWidth : 0
        anchors.left: parent.left
        anchors.verticalCenter: parent.verticalCenter
        text: wurzel.titel
        stufe: "titel"
    }
    Schrift {
        anchors.left: name.right
        anchors.leftMargin: name.visible ? 10 : 0
        anchors.verticalCenter: parent.verticalCenter
        text: wurzel.zusatz === "" ? "" : wurzel.seitenTitel && /^[0-9.,  ]+$/.test(wurzel.zusatz) ? (wurzel.zusatz.trim() === "1" ? Sprache.t("1 Eintrag", "1 item") : Sprache.t("%1 Einträge", "%1 items").arg(wurzel.zusatz)) : wurzel.zusatz
        leise: true
    }
    Row {
        id: reihe
        anchors.right: parent.right
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
    }
}
