import QtQuick
import qs.dienste
import qs.bausteine

// Internetradio: Sender als Karten, ein Klick spielt.
Item {
    id: wurzel

    property Item radioForm: null
    Seitenliste {
        id: liste
        args: ({ art: "radio" })
    }
    Kopf {
        id: kopf
        x: 24
        width: parent.width - 48
        titel: Sprache.t("Radio", "Radio")
        Knopf {
            height: 30
            symbol: "add"
            text: Sprache.t("Sender", "Station")
            onGedrueckt: wurzel.radioForm.auf()
        }
    }
    GridView {
        id: gitter
        anchors {
            top: kopf.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            topMargin: 14
            leftMargin: 22
            rightMargin: 14
        }
        clip: true
        cellWidth: Math.floor(width / Math.max(1, Math.floor(width / 260)))
        cellHeight: 84
        model: liste.anzahl
        delegate: Item {
            id: zelle
            required property int index
            readonly property var d: (liste.v, liste.zeile(index))
            readonly property bool laeuftHier: Bibliothek.titel?.id === d?.id
            width: gitter.cellWidth
            height: gitter.cellHeight
            Karte {
                anchors.fill: parent
                anchors.margins: 6
                beruehrt: maus.containsMouse
                Rectangle {
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 44
                    height: 44
                    radius: 22
                    color: zelle.laeuftHier ? Optik.akzent : Qt.alpha(Optik.akzent, 0.16)
                    Symbol {
                        anchors.centerIn: parent
                        name: zelle.laeuftHier && Bibliothek.laeuft ? "graphic_eq" : "radio"
                        color: zelle.laeuftHier ? Optik.aufAkzent : Optik.akzent
                    }
                }
                Column {
                    x: 68
                    width: parent.width - 110
                    anchors.verticalCenter: parent.verticalCenter
                    Schrift {
                        width: parent.width
                        text: zelle.d?.name ?? ""
                        font.weight: Font.DemiBold
                    }
                    Schrift {
                        width: parent.width
                        text: zelle.laeuftHier && Bibliothek.titel?.titel !== zelle.d?.name ? Bibliothek.titel.titel : (zelle.d?.adresse ?? "")
                        leise: true
                        groesse: Optik.klein
                    }
                }
                MouseArea {
                    id: maus
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: e => {
                        if (e.button === Qt.RightButton)
                            Ansicht.menue.zeige(this, e.x, e.y, [{ symbol: "delete", text: Sprache.t("Sender entfernen", "Remove station"), gefahr: true, tun: () => Bibliothek.tue("quelle_entferne", { id: zelle.d.id }) }]);
                        else
                            Bibliothek.spiele({ titel: [zelle.d.id] });
                    }
                }
            }
        }
    }
    Leer {
        anchors.centerIn: gitter
        visible: liste.geladen && liste.anzahl === 0
        symbol: "radio"
        titel: Sprache.t("Noch keine Sender", "No stations yet")
        text: Sprache.t("Füge einen Sender mit seiner Stream-Adresse hinzu.", "Add a station by its stream address.")
        Knopf {
            height: 38
            aktiv: true
            symbol: "add"
            text: Sprache.t("Sender hinzufügen", "Add a station")
            onGedrueckt: wurzel.radioForm.auf()
        }
    }
}
