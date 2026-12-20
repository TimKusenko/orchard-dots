import QtQuick
import qs.dienste
import qs.bausteine

// Glas-Pille über den Bildern: Auswahl, Ordner, Farben, Suche, Ansicht.
Item {
    id: wurzel

    required property var bestand
    property bool raster: false
    property bool ordnerOffen: false
    property alias feld: feld
    property bool sucht: false
    signal ansicht
    signal zufall
    signal zurueck

    implicitWidth: reihe.implicitWidth + 16
    implicitHeight: 50

    component Rund: Knopf {
        width: 36
        height: 36
        radius: 18
        symbolGroesse: 19
        flach: true
        anchors.verticalCenter: parent?.verticalCenter
    }
    component Strich: Rectangle {
        width: 1
        height: 20
        color: Optik.linie
        anchors.verticalCenter: parent?.verticalCenter
    }

    Row {
        id: reihe
        anchors.centerIn: parent
        height: 36
        spacing: 6

        Knopf {
            height: 36
            radius: 18
            text: Sprache.t("Alle", "All") + "  " + wurzel.bestand.alle.length
            aktiv: wurzel.bestand.filter === "alle" && wurzel.bestand.farbe === "" && wurzel.bestand.unterordner === ""
            onGedrueckt: {
                wurzel.bestand.filter = "alle";
                wurzel.bestand.farbe = "";
                wurzel.bestand.unterordner = "";
            }
        }
        Rund {
            symbol: "favorite"
            aktiv: wurzel.bestand.filter === "favoriten"
            Accessible.name: Sprache.t("Favoriten", "Favourites")
            onGedrueckt: wurzel.bestand.filter = aktiv ? "alle" : "favoriten"
        }
        Rund {
            visible: wurzel.bestand.unterordnerListe.length > 0
            symbol: wurzel.ordnerOffen ? "folder_open" : "folder"
            aktiv: wurzel.bestand.unterordner !== ""
            Accessible.name: Sprache.t("Ordner", "Folders")
            onGedrueckt: wurzel.ordnerOffen = !wurzel.ordnerOffen
        }
        Rund {
            symbol: "shuffle"
            enabled: wurzel.bestand.gezeigt.length > 1
            Accessible.name: Sprache.t("Zufälliges Bild", "Random image")
            onGedrueckt: wurzel.zufall()
        }
        Strich {}
        Repeater {
            model: wurzel.bestand.arten
            Item {
                id: punkt
                required property var modelData
                readonly property bool an: wurzel.bestand.farbe === modelData.id
                readonly property bool gibtEs: wurzel.bestand.alle.some(p => wurzel.bestand.farben[p] === modelData.id)
                width: 25
                height: 36
                opacity: gibtEs || an ? 1 : 0.28
                Accessible.role: Accessible.Button
                Accessible.name: Sprache.t(modelData.de, modelData.en)
                Rectangle {
                    anchors.centerIn: parent
                    width: punkt.an ? 27 : punktMaus.containsMouse ? 24 : 20
                    height: width
                    radius: width / 2
                    color: "transparent"
                    border.width: punkt.an ? 2 : 0
                    border.color: Optik.text
                    Behavior on width {
                        NumberAnimation {
                            duration: Bewegung.effekt
                        }
                    }
                    Rectangle {
                        anchors.fill: parent
                        anchors.margins: punkt.an ? 4 : 0
                        radius: width / 2
                        color: punkt.modelData.farbe
                        border.width: 1
                        border.color: "#40ffffff"
                    }
                }
                MouseArea {
                    id: punktMaus
                    anchors.fill: parent
                    hoverEnabled: true
                    enabled: punkt.gibtEs || punkt.an
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Klang.spiele("klick");
                        wurzel.bestand.farbe = punkt.an ? "" : punkt.modelData.id;
                    }
                }
            }
        }
        Strich {}
        Rund {
            symbol: wurzel.raster ? "view_carousel" : "grid_view"
            Accessible.name: wurzel.raster ? Sprache.t("Als Streifen", "As a strip") : Sprache.t("Als Raster", "As a grid")
            onGedrueckt: wurzel.ansicht()
        }
        Rund {
            visible: !wurzel.sucht
            symbol: "search"
            Accessible.name: Sprache.t("Suchen", "Search")
            onGedrueckt: {
                wurzel.sucht = true;
                feld.feld.forceActiveFocus();
            }
        }
        Suchfeld {
            id: feld
            anchors.verticalCenter: parent.verticalCenter
            visible: wurzel.sucht
            width: 170
            height: 36
            hinweis: Sprache.t("Name", "Name")
            onTextChanged: wurzel.bestand.frage = text
            onAngenommen: wurzel.zurueck()
            feld.Keys.onDownPressed: wurzel.zurueck()
            feld.Keys.onEscapePressed: {
                text = "";
                wurzel.sucht = false;
                wurzel.zurueck();
            }
        }
    }
}
