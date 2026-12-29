import QtQuick
import qs.dienste
import qs.bausteine

// Internetradio: Sender als Karten, ein Klick spielt, noch einer hält an. Rechtsklick oder ⋯: ändern, entfernen.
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
        zusatz: liste.anzahl === 0 ? "" : liste.anzahl === 1 ? Sprache.t("1 Sender", "1 station") : Sprache.t(liste.anzahl + " Sender", liste.anzahl + " stations")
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
        cellHeight: 92
        model: liste.anzahl
        delegate: Item {
            id: zelle
            required property int index
            readonly property var d: (liste.v, liste.zeile(index))
            readonly property bool laeuftHier: Bibliothek.titel?.id === d?.id
            function menue(von, x, y) {
                Ansicht.menue.zeige(von, x, y, [
                    { symbol: laeuftHier && Bibliothek.laeuft ? "pause" : "play_arrow", text: laeuftHier && Bibliothek.laeuft ? Sprache.t("Anhalten", "Pause") : Sprache.t("Abspielen", "Play"), tun: () => klick() },
                    { symbol: "edit", text: Sprache.t("Ändern …", "Edit …"), tun: () => wurzel.radioForm.bearbeite(d) },
                    null,
                    { symbol: "delete", text: Sprache.t("Sender entfernen", "Remove station"), gefahr: true, tun: () => Bibliothek.tue("quelle_entferne", { id: d.id }) }
                ]);
            }
            // Der laufende Sender: ein Klick hält an bzw. spielt weiter, statt neu zu verbinden.
            function klick() {
                if (laeuftHier)
                    Bibliothek.taste("umschalten");
                else
                    Bibliothek.spiele({ titel: [d.id] });
            }
            width: gitter.cellWidth
            height: gitter.cellHeight
            Karte {
                anchors.fill: parent
                anchors.margins: 6
                beruehrt: maus.containsMouse
                Rectangle {
                    anchors.fill: parent
                    visible: zelle.laeuftHier
                    radius: Optik.kartenRundung
                    color: "transparent"
                    border.width: 1.5
                    border.color: Qt.alpha(Optik.akzent, 0.7)
                }
                Rectangle {
                    x: 14
                    anchors.verticalCenter: parent.verticalCenter
                    width: 52
                    height: 52
                    radius: 26
                    color: zelle.laeuftHier ? Optik.akzent : Qt.alpha(Optik.akzent, 0.16)
                    Symbol {
                        anchors.centerIn: parent
                        // Unter dem Zeiger zeigt die Scheibe, was ein Klick tut.
                        name: maus.containsMouse ? (zelle.laeuftHier && Bibliothek.laeuft ? "pause" : "play_arrow") : zelle.laeuftHier && Bibliothek.laeuft ? "graphic_eq" : "radio"
                        voll: maus.containsMouse
                        groesse: 24
                        color: zelle.laeuftHier ? Optik.aufAkzent : Optik.akzent
                    }
                }
                Column {
                    x: 80
                    width: parent.width - 80 - 48
                    anchors.verticalCenter: parent.verticalCenter
                    Schrift {
                        width: parent.width
                        text: zelle.d?.name ?? ""
                        font.weight: Font.DemiBold
                    }
                    Item {
                        width: 1
                        height: 2
                    }
                    Schrift {
                        width: parent.width
                        text: zelle.laeuftHier && Bibliothek.titel?.titel !== zelle.d?.name ? Bibliothek.titel.titel : (zelle.d?.adresse ?? "")
                        stufe: "klein"
                    }
                }
                MouseArea {
                    id: maus
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton
                    onClicked: e => {
                        if (e.button === Qt.RightButton)
                            zelle.menue(this, e.x, e.y);
                        else
                            zelle.klick();
                    }
                }
                Knopf {
                    anchors.right: parent.right
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: 32
                    height: 32
                    flach: true
                    symbol: "more_horiz"
                    opacity: maus.containsMouse || beruehrt || activeFocus ? 1 : 0
                    Accessible.name: Sprache.t("Mehr zum Sender", "More for this station")
                    onGedrueckt: zelle.menue(this, 0, height + 4)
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
