import QtQuick
import QtQuick.Controls
import qs.dienste
import qs.bausteine

// Alle Titel, seitenweise: auch 20 000 Zeilen bleiben flüssig.
Item {
    id: wurzel

    property string sort: "name"
    property bool favoriten: false

    Seitenliste {
        id: liste
        args: ({ art: "titel", sort: wurzel.sort, favoriten: wurzel.favoriten })
    }
    Kopf {
        id: kopf
        x: 28
        width: parent.width - 56
        titel: Sprache.t("Titel", "Songs")
        zusatz: liste.geladen ? liste.anzahl.toLocaleString(Sprache.gebiet, "f", 0) : ""
        Knopf {
            height: 30
            symbol: "shuffle"
            text: Sprache.t("Zufällig", "Shuffle")
            onGedrueckt: Bibliothek.spiele({ art: "alle", id: wurzel.sort, zufall: true, favoriten: wurzel.favoriten })
        }
        Knopf {
            height: 30
            flach: !wurzel.favoriten
            aktiv: wurzel.favoriten
            symbol: "favorite"
            text: Sprache.t("Favoriten", "Favourites")
            onGedrueckt: wurzel.favoriten = !wurzel.favoriten
        }
        Repeater {
            model: [["name", Sprache.t("A–Z", "A–Z")], ["kuenstler", Sprache.t("Künstler", "Artist")], ["neu", Sprache.t("Neu", "New")], ["oft", Sprache.t("Oft", "Most")]]
            Knopf {
                required property var modelData
                height: 30
                flach: wurzel.sort !== modelData[0]
                aktiv: wurzel.sort === modelData[0]
                text: modelData[1]
                onGedrueckt: wurzel.sort = modelData[0]
            }
        }
    }
    ListView {
        id: zeilen
        anchors {
            top: kopf.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            topMargin: 12
            leftMargin: 18
            rightMargin: 14
        }
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        cacheBuffer: 600
        model: liste.anzahl
        ScrollBar.vertical: ScrollBar {}
        delegate: TitelZeile {
            required property int index
            width: zeilen.width - 10
            titel: (liste.v, liste.zeile(index))
            onSpielen: Bibliothek.spiele({ art: "alle", id: wurzel.sort, ab: index, favoriten: wurzel.favoriten })
            onMenue: (x, y) => Ansicht.titelMenue(this, x, y, titel)
        }
    }
    Leer {
        anchors.centerIn: zeilen
        visible: liste.geladen && liste.anzahl === 0
        symbol: wurzel.favoriten ? "favorite" : "music_note"
        titel: wurzel.favoriten ? Sprache.t("Noch keine Favoriten", "No favourites yet") : Sprache.t("Noch keine Titel", "No songs yet")
        text: wurzel.favoriten ? Sprache.t("Tippe bei einem Titel auf das Herz.", "Tap the heart next to a song.") : ""
    }
}
