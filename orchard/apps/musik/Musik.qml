import QtQuick
import qs.dienste
import qs.bausteine

// Inhalt des Fensters: oben Zurück und Suche, in der Mitte die Seite, unten der Mini-Player.
FocusScope {
    id: wurzel

    property alias suchfeld: suche
    readonly property bool zurueckGeht: Ansicht.laeuftOffen || Ansicht.weg.length > 0 || Ansicht.suche !== ""
    readonly property string seite: Ansicht.suche !== "" ? "suche" : Ansicht.oben ? "detail" : Ansicht.seite

    Component.onCompleted: {
        Ansicht.menue = menue;
        Ansicht.listenWahl = listenWahl;
        Ansicht.frage = frage;
    }

    // Oben
    Item {
        id: oben
        x: 20
        y: 12
        width: parent.width - 40
        height: 40
        Knopf {
            id: zurueck
            visible: wurzel.zurueckGeht
            anchors.verticalCenter: parent.verticalCenter
            width: 36
            height: 36
            flach: true
            symbol: Ansicht.laeuftOffen ? "keyboard_arrow_down" : "arrow_back"
            Accessible.name: Sprache.t("Zurück", "Back")
            onGedrueckt: Ansicht.zurueck()
        }
        Rectangle {
            visible: Bibliothek.ohneNetz
            anchors.left: zurueck.visible ? zurueck.right : parent.left
            anchors.leftMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            width: netz.implicitWidth + 40
            height: 30
            radius: 15
            color: Qt.alpha(Optik.warnung, 0.16)
            Symbol {
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                name: "cloud_off"
                groesse: 16
                color: Optik.warnung
            }
            Schrift {
                id: netz
                x: 32
                anchors.verticalCenter: parent.verticalCenter
                text: Einstellungen.wert("musik.nurOffline", false) ? Sprache.t("Nur Heruntergeladenes", "Downloads only") : Sprache.t("Ohne Netz · nur Heruntergeladenes", "Offline · downloads only")
                groesse: Optik.klein
                color: Optik.warnung
            }
        }
        Suchfeld {
            id: suche
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(320, parent.width * 0.45)
            height: 36
            hinweis: Sprache.t("Suchen  (Strg+F)", "Search  (Ctrl+F)")
            text: Ansicht.suche
            onTextChanged: if (text !== Ansicht.suche) {
                Ansicht.suche = text;
                Ansicht.weg = [];
                Ansicht.laeuftOffen = false;
            }
            feld.Keys.onEscapePressed: {
                Ansicht.suche = "";
                wurzel.forceActiveFocus();
            }
        }
    }

    // Mitte
    Item {
        id: mitte
        anchors {
            top: oben.bottom
            topMargin: 10
            left: parent.left
            right: parent.right
            bottom: mini.visible ? mini.top : parent.bottom
            bottomMargin: 8
        }
        clip: true
        Loader {
            anchors.fill: parent
            active: Bibliothek.leer
            sourceComponent: Item {
                Leer {
                    anchors.centerIn: parent
                    symbol: "library_music"
                    titel: Sprache.t("Deine Musik, überall", "Your music, everywhere")
                    text: Sprache.t("Verbinde deinen eigenen Musikserver, nimm die Musik auf diesem Computer oder füge Radiosender hinzu. Heruntergeladenes läuft auch ohne Netz.", "Connect your own music server, use the music on this computer or add radio stations. Downloads also play without a network.")
                    Knopf {
                        height: 40
                        aktiv: true
                        symbol: "dns"
                        text: Sprache.t("Server verbinden", "Connect a server")
                        onGedrueckt: serverForm.neu(null)
                    }
                    Knopf {
                        height: 40
                        symbol: "folder"
                        text: Sprache.t("Dieser Computer", "This computer")
                        onGedrueckt: Bibliothek.tue("quelle_speichere", { art: "ordner" })
                    }
                    Knopf {
                        height: 40
                        symbol: "radio"
                        text: Sprache.t("Radio", "Radio")
                        onGedrueckt: radioForm.auf()
                    }
                }
            }
        }
        Item {
            anchors.fill: parent
            visible: !Bibliothek.leer || wurzel.seite === "einrichten"
            Loader {
                anchors.fill: parent
                active: wurzel.seite === "start"
                sourceComponent: Start {}
            }
            Loader {
                anchors.fill: parent
                active: wurzel.seite === "alben"
                sourceComponent: Raster {
                    art: "alben"
                    titel: Sprache.t("Alben", "Albums")
                    sortierungen: [["name", Sprache.t("A–Z", "A–Z")], ["kuenstler", Sprache.t("Künstler", "Artist")], ["neu", Sprache.t("Neu", "New")], ["jahr", Sprache.t("Jahr", "Year")], ["oft", Sprache.t("Oft", "Most")]]
                }
            }
            Loader {
                anchors.fill: parent
                active: wurzel.seite === "kuenstler"
                sourceComponent: Raster {
                    art: "kuenstler"
                    titel: Sprache.t("Künstler", "Artists")
                }
            }
            Loader {
                anchors.fill: parent
                active: wurzel.seite === "titel"
                sourceComponent: Titelliste {}
            }
            Loader {
                anchors.fill: parent
                active: wurzel.seite === "listen"
                sourceComponent: Raster {
                    art: "listen"
                    titel: Sprache.t("Listen", "Playlists")
                    leerText: Sprache.t("Neue Listen legst du über das Menü eines Titels an („Zu einer Liste …“). Sie landen auch auf dem Server.", "Create playlists from a song’s menu (“Add to playlist …”). They are saved on the server too.")
                }
            }
            Loader {
                anchors.fill: parent
                active: wurzel.seite === "radio"
                sourceComponent: Radio {
                    radioForm: radioForm
                }
            }
            Loader {
                anchors.fill: parent
                active: wurzel.seite === "offline"
                sourceComponent: Offline {}
            }
            Loader {
                anchors.fill: parent
                active: wurzel.seite === "einrichten"
                sourceComponent: Einrichten {
                    serverForm: serverForm
                    radioForm: radioForm
                }
            }
            Loader {
                anchors.fill: parent
                active: wurzel.seite === "suche"
                sourceComponent: Suche {}
            }
            Loader {
                anchors.fill: parent
                active: wurzel.seite === "detail"
                sourceComponent: Detail {
                    art: Ansicht.oben?.art ?? "album"
                    kennung: Ansicht.oben?.id ?? ""
                }
            }
        }
        // „Läuft gerade" schiebt sich von unten über die Seite.
        Loader {
            id: laeuft
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            active: Ansicht.laeuftOffen || zeigt.running
            z: 10
            sourceComponent: Rectangle {
                color: Optik.grund
                radius: Optik.kartenRundung
                border.width: 1
                border.color: Optik.kartenLinie
                Laeuft {
                    anchors.fill: parent
                }
            }
            opacity: Ansicht.laeuftOffen ? 1 : 0
            transform: Translate {
                y: Ansicht.laeuftOffen ? 0 : 40
                Behavior on y {
                    NumberAnimation {
                        duration: Bewegung.oeffnen
                        easing.type: Easing.BezierSpline
                        easing.bezierCurve: Bewegung.weich
                    }
                }
            }
            Behavior on opacity {
                NumberAnimation {
                    id: zeigt
                    duration: Bewegung.effekt
                }
            }
        }
    }
    Meldung {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: mini.visible ? mini.top : parent.bottom
        anchors.bottomMargin: 12
    }
    MiniSpieler {
        id: mini
        visible: !Ansicht.laeuftOffen && (Bibliothek.titel !== null || (Bibliothek.stand.anzahl ?? 0) > 0)
        x: 12
        width: parent.width - 24
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 10
    }

    ServerForm {
        id: serverForm
    }
    RadioForm {
        id: radioForm
    }
    ListenWahl {
        id: listenWahl
    }
    Menue {
        id: menue
    }
    Rueckfrage {
        id: frage
    }
}
