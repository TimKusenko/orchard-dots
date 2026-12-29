import QtQuick
import qs.dienste
import qs.bausteine

// Inhalt des Fensters: in der Mitte die Seite, unten der Mini-Player. Zurück und Suche stehen in der
// Werkzeugleiste des gemeinsamen Rahmens (musik.qml).
FocusScope {
    id: wurzel

    readonly property bool zurueckGeht: Ansicht.laeuftOffen || Ansicht.weg.length > 0 || Ansicht.suche !== ""
    // Aus der Suche geöffnete Alben und Künstler liegen über der Suche; Zurück führt wieder zu ihr.
    readonly property string seite: Ansicht.oben ? "detail" : Ansicht.suche !== "" ? "suche" : Ansicht.seite
    // Suche und Seiten aus dem Netz gehen auch ohne eigene Quellen.
    readonly property bool ohneQuellenOk: seite === "einrichten" || seite === "suche" || seite === "detail" || seite === "spotify" || seite === "offline" || seite === "frei"

    Component.onCompleted: {
        Ansicht.menue = menue;
        Ansicht.listenWahl = listenWahl;
        Ansicht.frage = frage;
        Ansicht.nachtragen = nachtragen;
        Ansicht.quelleWahl = quelleWahl;
    }

    // Oben: Zurück, Hinweis ohne Netz und Suche stehen in der Werkzeugleiste des Fensters (musik.qml).
    // Mitte
    Item {
        id: mitte
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            bottom: mini.visible ? mini.top : parent.bottom
            bottomMargin: 12 // der Inhalt hört über dem Spieler auf, statt hart an ihm abzureißen
        }
        clip: true
        Loader {
            anchors.fill: parent
            active: Bibliothek.leer && !wurzel.ohneQuellenOk
            sourceComponent: Item {
                Leer {
                    anchors.centerIn: parent
                    symbol: "library_music"
                    titel: Sprache.t("Deine Musik, überall", "Your music, everywhere")
                    text: Einstellungen.wert("musik.netzSuche", true) ? Sprache.t("Such oben nach einem Titel, Künstler oder Album – alles aus dem Netz, mit Cover und Liedangaben. Oder verbinde deinen Musikserver, nimm die Musik auf diesem Computer oder füge Radiosender hinzu.", "Search above for a song, artist or album – everything from the web, with cover and details. Or connect your music server, use the music on this computer or add radio stations.") : Sprache.t("Verbinde deinen eigenen Musikserver, nimm die Musik auf diesem Computer oder füge Radiosender hinzu. Heruntergeladenes läuft auch ohne Netz.", "Connect your own music server, use the music on this computer or add radio stations. Downloads also play without a network.")
                    Knopf {
                        height: 40
                        aktiv: true
                        symbol: "dns"
                        text: Sprache.t("Server verbinden", "Connect a server")
                        onGedrueckt: serverFormular.neu(null)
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
                        onGedrueckt: radioFormular.auf()
                    }
                }
            }
        }
        Item {
            anchors.fill: parent
            visible: !Bibliothek.leer || wurzel.ohneQuellenOk
            Loader {
                anchors.fill: parent
                active: wurzel.seite === "start"
                sourceComponent: Start {}
            }
            Loader {
                anchors.fill: parent
                active: wurzel.seite === "entdecken"
                sourceComponent: Entdecken {}
            }
            Loader {
                anchors.fill: parent
                active: wurzel.seite === "neu"
                sourceComponent: Raster {
                    art: "alben"
                    titel: Sprache.t("Zuletzt hinzugefügt", "Recently added")
                    sort: "neu"
                }
            }
            Loader {
                anchors.fill: parent
                active: wurzel.seite === "spotify"
                sourceComponent: Spotify {}
            }
            Loader {
                anchors.fill: parent
                active: wurzel.seite === "frei"
                sourceComponent: FreieMusik {}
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
                    titel: Sprache.t("Playlists", "Playlists")
                    leerText: Sprache.t("Neue Playlists legst du über das Menü eines Titels an („Zu einer Liste …“) oder aus einer Textliste. Sie landen auch auf dem Server.", "Create playlists from a song’s menu (“Add to playlist …”) or from a text list. They are saved on the server too.")
                    aktionText: Sprache.t("Aus Text …", "From text …")
                    aktionSymbol: "playlist_add"
                    onAktion: textListe.auf()
                }
            }
            Loader {
                anchors.fill: parent
                active: wurzel.seite === "radio"
                sourceComponent: Radio {
                    radioForm: radioFormular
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
                    serverForm: serverFormular
                    radioForm: radioFormular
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

    // Eigene Namen: „serverForm: serverForm“ in Einrichten {} zeigte auf sich selbst (Bindungsschleife).
    ServerForm {
        id: serverFormular
    }
    RadioForm {
        id: radioFormular
    }
    ListenWahl {
        id: listenWahl
    }
    TextListe {
        id: textListe
    }
    Nachtragen {
        id: nachtragen
    }
    QuelleWahl {
        id: quelleWahl
    }
    Menue {
        id: menue
    }
    Rueckfrage {
        id: frage
    }
}
