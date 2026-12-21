import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.module.musik

// Medien: oben die Platte mit Titel, Zeitleiste und Knöpfen, darunter Equalizer oder Liedtext.
Item {
    id: wurzel

    readonly property var s: Medien.spieler
    readonly property bool kranz: Einstellungen.wert("uebersicht.strahlen", true)
    readonly property string ansicht: Einstellungen.wert("musik.ansicht", "equalizer") === "liedtext" ? "liedtext" : "equalizer"
    readonly property url cover: Medien.da ? (s?.trackArtUrl ?? "") : ""
    implicitHeight: oben.height + 12 + unten.height
    Component.onCompleted: Medien.gebraucht++
    Component.onDestruction: Medien.gebraucht--

    Karte {
        id: oben
        width: parent.width
        height: 236
        CoverHauch {
            anchors.fill: parent
            radius: parent.radius
            cover: wurzel.cover
        }
        Platte {
            id: platte
            x: 8
            anchors.verticalCenter: parent.verticalCenter
            width: 224
            cover: wurzel.cover
            da: Medien.da
            laeuft: Medien.laeuft
            kranz: wurzel.kranz
        }

        // Es läuft nichts
        Column {
            visible: !Medien.da
            anchors {
                left: platte.right
                right: parent.right
                leftMargin: 20
                rightMargin: 24
                verticalCenter: parent.verticalCenter
            }
            spacing: 8
            Schrift {
                text: Sprache.t("Gerade ist es still", "It’s quiet right now")
                groesse: 24
                font.weight: Font.DemiBold
            }
            Schrift {
                width: parent.width
                wrapMode: Text.Wrap
                leise: true
                lineHeight: 1.2
                text: Sprache.t("Starte Musik oder ein Video – im Player oder im Browser. Cover, Titel und Knöpfe erscheinen dann hier.", "Play music or a video in a player or the browser. Cover, title and controls then show up here.")
            }
            Item {
                width: 1
                height: 4
            }
            Knopf {
                symbol: "library_music"
                text: Sprache.t("Musik öffnen", "Open Music")
                aktiv: true
                onGedrueckt: {
                    Quickshell.execDetached(["orchard-app", "musik"]);
                    Flaechen.schliesse();
                }
            }
        }

        Item {
            visible: Medien.da
            anchors {
                left: platte.right
                right: parent.right
                top: parent.top
                bottom: parent.bottom
                leftMargin: 16
                rightMargin: 20
                topMargin: 18
                bottomMargin: 14
            }
            Column {
                id: text
                width: parent.width
                spacing: 2
                Schrift {
                    width: parent.width
                    text: wurzel.s?.trackTitle ?? ""
                    groesse: 22
                    font.weight: Font.DemiBold
                }
                Schrift {
                    width: parent.width
                    text: [wurzel.s?.trackArtist ?? "", wurzel.s?.trackAlbum ?? ""].filter(x => x !== "").join("  ·  ") || Medien.name(wurzel.s)
                    groesse: Optik.gross + 1
                    color: Optik.akzent
                }
            }
            // Woher und wohin: Player und Lautsprecher
            Row {
                id: pillen
                anchors.top: text.bottom
                anchors.topMargin: 10
                spacing: 6
                z: 2
                Knopf {
                    height: 30
                    radius: 15
                    symbol: Medien.laeuft ? "graphic_eq" : "music_note"
                    symbolGroesse: 16
                    text: Medien.name(wurzel.s)
                    opacity: 1
                    enabled: Medien.alle.length > 1
                    Accessible.name: Sprache.t("Player wechseln: ", "Switch player: ") + text
                    onGedrueckt: Medien.naechster()
                }
                AusgabeWahl {}
            }
            Zeitleiste {
                id: leiste
                anchors.top: pillen.bottom
                anchors.topMargin: 12
                width: parent.width
                ort: Medien.ort
                laenge: Medien.laenge
                laeuft: Medien.laeuft
                springbar: wurzel.s?.canSeek ?? false
                onGesprungen: t => Medien.springe(Medien.laenge > 0 ? t / Medien.laenge : 0)
            }
            Item {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 46
                MedienKnoepfe {
                    anchors.verticalCenter: parent.verticalCenter
                    x: -6
                    gross: 46
                    spacing: 6
                    alles: true
                }
                // Lautstärke dieses Players (nicht des ganzen Rechners)
                Row {
                    visible: (wurzel.s?.volumeSupported ?? false) && (wurzel.s?.canControl ?? false)
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 6
                    Symbol {
                        anchors.verticalCenter: parent.verticalCenter
                        name: (wurzel.s?.volume ?? 1) <= 0.001 ? "volume_off" : (wurzel.s?.volume ?? 1) < 0.5 ? "volume_down" : "volume_up"
                        groesse: 18
                        color: Optik.leise
                    }
                    Regler {
                        anchors.verticalCenter: parent.verticalCenter
                        width: 104
                        height: 8
                        name: Sprache.t("Lautstärke des Players", "Player volume")
                        wert: wurzel.s?.volume ?? 0
                        onBewegt: v => wurzel.s.volume = v
                    }
                }
            }
        }
    }

    Karte {
        id: unten
        y: oben.height + 12
        width: parent.width
        height: 250
        Umschalter {
            id: wahl
            x: 14
            y: 14
            z: 1
            wahl: wurzel.ansicht
            wahlen: [{ id: "equalizer", text: Sprache.t("Equalizer", "Equalizer"), symbol: "tune" }, { id: "liedtext", text: Sprache.t("Liedtext", "Lyrics"), symbol: "lyrics" }]
            onGewaehlt: id => Einstellungen.setze("musik.ansicht", id)
        }
        Loader {
            anchors.fill: parent
            anchors.margins: 14
            sourceComponent: wurzel.ansicht === "liedtext" ? liedtext : equalizer
        }
        Component {
            id: equalizer
            Equalizer {
                obenLinks: wahl.width + 12
            }
        }
        Component {
            id: liedtext
            LiedtextAnsicht {
                obenLinks: wahl.width + 12
                titel: Medien.da ? wurzel.s?.trackTitle ?? "" : ""
                kuenstler: wurzel.s?.trackArtist ?? ""
                album: wurzel.s?.trackAlbum ?? ""
                datei: Medien.datei
                ort: Medien.ort
                laenge: Medien.laenge
                laeuft: Medien.laeuft
                springbar: wurzel.s?.canSeek ?? false
                onGesprungen: t => Medien.springe(Medien.laenge > 0 ? t / Medien.laenge : 0)
            }
        }
    }
}
