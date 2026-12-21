import QtQuick
import QtQuick.Controls
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam

// Quellen (Server, Ordner, Radio) und wie Musik klingt. Seltenes steht unten.
Flickable {
    id: wurzel

    property Item serverForm: null
    property Item radioForm: null
    readonly property bool hatOrdner: Bibliothek.quellen.some(q => q.art === "ordner")

    clip: true
    contentHeight: spalte.height + 40
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar {}

    Column {
        id: spalte
        x: 24
        width: wurzel.width - 48
        spacing: 16

        Kopf {
            width: parent.width
            titel: Sprache.t("Quellen", "Sources")
        }
        Repeater {
            model: Bibliothek.quellen
            Karte {
                id: karte
                required property var modelData
                readonly property bool fehlt: !modelData.online || (modelData.fehler?.fehler ?? "") !== ""
                width: spalte.width
                height: 74 + (fehlt ? meldung.height + 6 : 0)
                Rectangle {
                    x: 16
                    y: 16
                    width: 42
                    height: 42
                    radius: 21
                    color: Qt.alpha(karte.fehlt ? Optik.warnung : Optik.akzent, 0.16)
                    Symbol {
                        anchors.centerIn: parent
                        name: karte.modelData.art === "ordner" ? "folder" : karte.fehlt ? "cloud_off" : "dns"
                        color: karte.fehlt ? Optik.warnung : Optik.akzent
                    }
                }
                Column {
                    x: 72
                    y: 17
                    width: parent.width - 72 - knoepfe.width - 24
                    spacing: 2
                    Schrift {
                        width: parent.width
                        text: karte.modelData.art === "ordner" ? Sprache.t("Dieser Computer", "This computer") : karte.modelData.name
                        font.weight: Font.DemiBold
                    }
                    Schrift {
                        width: parent.width
                        leise: true
                        groesse: Optik.klein
                        text: (karte.modelData.art === "ordner" ? Bibliothek.musikordner : karte.modelData.adresse) + " · " + (karte.modelData.abgleich ? Sprache.t("gleicht ab …", "syncing …") : Number(karte.modelData.titel).toLocaleString(Sprache.gebiet, "f", 0) + Sprache.t(" Titel", " songs"))
                    }
                    Schrift {
                        id: meldung
                        visible: karte.fehlt
                        width: parent.width
                        topPadding: 4
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        color: Optik.warnung
                        groesse: Optik.klein
                        text: (karte.modelData.fehler?.fehler ?? "") !== "" ? Sprache.t(karte.modelData.fehler.fehler, karte.modelData.fehler.error) : Sprache.t("Nicht erreichbar – Heruntergeladenes läuft weiter.", "Not reachable – downloads keep playing.")
                    }
                }
                Row {
                    id: knoepfe
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    y: 20
                    spacing: 4
                    Knopf {
                        width: 34
                        height: 34
                        flach: true
                        symbol: "sync"
                        enabled: !karte.modelData.abgleich
                        Accessible.name: Sprache.t("Jetzt abgleichen", "Sync now")
                        onGedrueckt: Bibliothek.tue("abgleich", { id: karte.modelData.id })
                    }
                    // Musik liegt woanders (z. B. auf einer zweiten Platte): Ordner wählen.
                    Knopf {
                        visible: karte.modelData.art === "ordner"
                        width: 34
                        height: 34
                        flach: true
                        symbol: "folder_open"
                        Accessible.name: Sprache.t("Ordner ändern …", "Change folder …")
                        onGedrueckt: ordnerWahl.waehle()
                    }
                    Knopf {
                        visible: karte.modelData.art === "server"
                        width: 34
                        height: 34
                        flach: true
                        symbol: "edit"
                        Accessible.name: Sprache.t("Bearbeiten", "Edit")
                        onGedrueckt: wurzel.serverForm.neu(karte.modelData)
                    }
                    Knopf {
                        width: 34
                        height: 34
                        flach: true
                        symbol: "delete"
                        Accessible.name: Sprache.t("Entfernen", "Remove")
                        onGedrueckt: Ansicht.frage.frage(Sprache.t("Quelle entfernen?", "Remove source?"), Sprache.t("Die Musik dieser Quelle verschwindet aus der Mediathek. Heruntergeladene Dateien bleiben auf diesem Computer, bis du sie unter „Offline“ löschst.", "The music of this source leaves the library. Downloaded files stay on this computer until you remove them under “Offline”."), Sprache.t("Entfernen", "Remove"), true, () => Bibliothek.tue("quelle_entferne", { id: karte.modelData.id }))
                    }
                }
            }
        }
        Flow {
            width: parent.width
            spacing: 8
            Knopf {
                height: 38
                aktiv: !Bibliothek.hatServer
                symbol: "dns"
                text: Sprache.t("Server verbinden", "Connect a server")
                onGedrueckt: wurzel.serverForm.neu(null)
            }
            Knopf {
                visible: !wurzel.hatOrdner
                height: 38
                symbol: "folder"
                text: Sprache.t("Musik auf diesem Computer", "Music on this computer")
                onGedrueckt: Bibliothek.tue("quelle_speichere", { art: "ordner" })
            }
            Knopf {
                height: 38
                symbol: "radio"
                text: Sprache.t("Radiosender", "Radio station")
                onGedrueckt: wurzel.radioForm.auf()
            }
        }
        Schrift {
            width: parent.width
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            leise: true
            groesse: Optik.klein
            text: Sprache.t("Server mit Subsonic-Schnittstelle, z. B. Navidrome, Gonic oder Airsonic. Das Passwort liegt verschlüsselt auf diesem Computer.", "Servers with a Subsonic interface, e.g. Navidrome, Gonic or Airsonic. The password is stored encrypted on this computer.")
        }

        Kopf {
            width: parent.width
            titel: Sprache.t("Wiedergabe", "Playback")
            seitenTitel: false
        }
        Karte {
            width: parent.width
            height: optionen.height + 24
            Column {
                id: optionen
                x: 18
                y: 12
                width: parent.width - 36
                Option {
                    width: parent.width
                    titel: Sprache.t("Gleich laut", "Even volume")
                    text: Sprache.t("Gleicht Lautstärke zwischen Titeln an (ReplayGain).", "Evens out volume between songs (ReplayGain).")
                    Auswahl {
                        werte: [["aus", Sprache.t("Aus", "Off")], ["track", Sprache.t("Titel", "Song")], ["album", Sprache.t("Album", "Album")]]
                        wert: Einstellungen.wert("musik.normalisieren", "album")
                        onGewaehlt: neu => Einstellungen.setze("musik.normalisieren", neu)
                    }
                }
                Option {
                    width: parent.width
                    titel: Sprache.t("Überblenden", "Crossfade")
                    Auswahl {
                        werte: [[0, Sprache.t("Aus", "Off")], [3, "3 s"], [6, "6 s"], [10, "10 s"]]
                        wert: Einstellungen.wert("musik.ueberblenden", 0)
                        onGewaehlt: neu => Einstellungen.setze("musik.ueberblenden", neu)
                    }
                }
                Option {
                    width: parent.width
                    titel: Sprache.t("Lückenlos", "Gapless")
                    text: Sprache.t("Live-Alben laufen ohne Pause durch.", "Live albums play without a pause.")
                    Schalter {
                        an: Einstellungen.wert("musik.lueckenlos", true)
                        name: Sprache.t("Lückenlos", "Gapless")
                        onUmgeschaltet: neu => Einstellungen.setze("musik.lueckenlos", neu)
                    }
                }
                Option {
                    width: parent.width
                    titel: Sprache.t("Qualität im Netz", "Streaming quality")
                    Auswahl {
                        werte: [["original", Sprache.t("Original", "Original")], ["320", "320"], ["192", "192"], ["128", "128"]]
                        wert: Einstellungen.wert("musik.qualitaet", "original")
                        onGewaehlt: neu => Einstellungen.setze("musik.qualitaet", neu)
                    }
                }
                Option {
                    width: parent.width
                    titel: Sprache.t("Bei getakteter Verbindung", "On metered connections")
                    text: Sprache.t("Handy-Hotspot o. Ä.: spart Datenvolumen.", "Phone hotspot and similar: saves data.")
                    Auswahl {
                        werte: [["original", Sprache.t("Original", "Original")], ["192", "192"], ["128", "128"], ["96", "96"]]
                        wert: Einstellungen.wert("musik.qualitaetGetaktet", "128")
                        onGewaehlt: neu => Einstellungen.setze("musik.qualitaetGetaktet", neu)
                    }
                }
                Option {
                    width: parent.width
                    titel: Sprache.t("An der letzten Stelle weiter", "Resume where you left off")
                    Schalter {
                        an: Einstellungen.wert("musik.weiterhoeren", true)
                        name: Sprache.t("An der letzten Stelle weiter", "Resume where you left off")
                        onUmgeschaltet: neu => Einstellungen.setze("musik.weiterhoeren", neu)
                    }
                }
                Option {
                    width: parent.width
                    titel: Sprache.t("Gehörtes an den Server melden", "Report plays to the server")
                    text: Sprache.t("Für „Oft gehört“ und Statistiken (Scrobble).", "For “Most played” and statistics (scrobble).")
                    Schalter {
                        an: Einstellungen.wert("musik.scrobbeln", true)
                        name: Sprache.t("Gehörtes an den Server melden", "Report plays to the server")
                        onUmgeschaltet: neu => Einstellungen.setze("musik.scrobbeln", neu)
                    }
                }
            }
        }
    }
    // Ordnerwahl für „Dieser Computer": nur der Dialog, ein nicht vorhandener Ordner wird abgelehnt.
    Ordnerwahl {
        id: ordnerWahl
        visible: false
        tippen: false
        titel: Sprache.t("Musikordner wählen", "Choose the music folder")
        pfad: Bibliothek.musikordner
        onGewaehlt: p => {
            Einstellungen.setze("musik.ordner", p);
            neuLesen.restart();
        }
    }
    Timer {
        id: neuLesen
        interval: 600 // die Einstellung ist dann sicher geschrieben
        onTriggered: Bibliothek.tue("quelle_speichere", { art: "ordner" })
    }
}
