import QtQuick
import QtQuick.Controls
import qs.dienste
import qs.bausteine

// Was auf diesem Computer liegt: Platz, laufendes Laden, Alben mit Größe zum Löschen.
Flickable {
    id: wurzel

    property var d: ({ alben: [] })
    readonly property var l: Bibliothek.laden
    function lade() {
        // Nicht an „fehler“ erkennen: die Antwort trägt den Zähler fehler (Anzahl fehlgeschlagener Downloads) mit.
        Bibliothek.rufe("offline", {}, o => {
            if (Array.isArray(o.alben))
                d = o;
        });
    }
    Component.onCompleted: if (Bibliothek.bereit)
        lade()
    Connections {
        target: Bibliothek
        function onVersionChanged() {
            wurzel.lade();
        }
        function onBereitChanged() {
            if (Bibliothek.bereit)
                wurzel.lade();
        }
        // Ein Titel wurde gerade als nicht gefunden übersprungen (oder wieder angestellt): Liste neu holen.
        function onLadenChanged() {
            if ((Bibliothek.laden.fehlt ?? 0) !== (wurzel.d.fehlt_liste ?? []).length || (Bibliothek.laden.da ?? 0) !== wurzel.zuletztDa)
                wurzel.lade();
        }
    }
    property int zuletztDa: 0
    onDChanged: zuletztDa = l.da ?? 0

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
            titel: Sprache.t("Offline", "Offline")
            zusatz: Sprache.t((wurzel.l.da ?? 0) + " Titel auf diesem Computer", (wurzel.l.da ?? 0) + " songs on this computer")
        }
        // Platz: eine große Zahl, ein Balken
        Karte {
            width: parent.width
            height: platz.height + 32
            Column {
                id: platz
                x: 18
                y: 16
                width: parent.width - 36
                spacing: 10
                Row {
                    spacing: 8
                    Schrift {
                        text: Bibliothek.groesse(wurzel.l.belegt ?? 0)
                        groesse: 30
                        font.weight: Font.Bold
                    }
                    Schrift {
                        anchors.baseline: parent.children[0].baseline
                        text: Sprache.t("von ", "of ") + Bibliothek.groesse(wurzel.l.grenze ?? 0) + Sprache.t(" belegt · ", " used · ") + Bibliothek.groesse(wurzel.l.frei ?? 0) + Sprache.t(" frei auf der Platte", " free on disk")
                        leise: true
                    }
                }
                Rectangle {
                    width: parent.width
                    height: 8
                    radius: 4
                    color: Optik.beruehrt
                    Rectangle {
                        height: parent.height
                        radius: 4
                        width: parent.width * Math.min(1, (wurzel.l.belegt ?? 0) / Math.max(1, wurzel.l.grenze ?? 1))
                        color: (wurzel.l.belegt ?? 0) > (wurzel.l.grenze ?? 1) * 0.9 ? Optik.warnung : Optik.akzent
                    }
                }
                // Laden läuft
                Row {
                    visible: (wurzel.l.wartet ?? 0) > 0 || (wurzel.l.fehler ?? 0) > 0
                    width: parent.width
                    spacing: 10
                    Symbol {
                        anchors.verticalCenter: parent.verticalCenter
                        name: wurzel.l.pause ? "pause_circle" : (wurzel.l.fehler ?? 0) > 0 && (wurzel.l.wartet ?? 0) === 0 ? "error" : "downloading"
                        color: (wurzel.l.fehler ?? 0) > 0 && (wurzel.l.wartet ?? 0) === 0 ? Optik.warnung : Optik.akzent
                    }
                    Schrift {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - 180
                        wrapMode: Text.Wrap
                        elide: Text.ElideNone
                        text: wurzel.l.meldung ? Sprache.t(wurzel.l.meldung.fehler, wurzel.l.meldung.error) : wurzel.l.pause ? Sprache.t("Angehalten · noch " + wurzel.l.wartet + " Titel", "Paused · " + wurzel.l.wartet + " songs left") : Sprache.t("Lädt · noch " + wurzel.l.wartet + " Titel", "Downloading · " + wurzel.l.wartet + " songs left") + ((wurzel.l.gesamt ?? 0) > 0 ? " · " + Math.round(100 * wurzel.l.bytes / wurzel.l.gesamt) + " %" : "")
                    }
                    Knopf {
                        anchors.verticalCenter: parent.verticalCenter
                        height: 32
                        symbol: wurzel.l.pause || (wurzel.l.fehler ?? 0) > 0 ? "play_arrow" : "pause"
                        text: wurzel.l.pause || (wurzel.l.fehler ?? 0) > 0 ? Sprache.t("Fortsetzen", "Resume") : Sprache.t("Pause", "Pause")
                        onGedrueckt: Bibliothek.tue("laden_pause", { an: !(wurzel.l.pause || (wurzel.l.fehler ?? 0) > 0) })
                    }
                }
            }
        }
        // Nicht gefunden: diese Titel wurden übersprungen, alles andere lädt weiter.
        Karte {
            id: fehltKarte
            readonly property var liste: wurzel.d.fehlt_liste ?? []
            property bool alle: false
            visible: liste.length > 0
            width: parent.width
            height: fehlt.height + 28
            Column {
                id: fehlt
                x: 18
                y: 14
                width: parent.width - 36
                spacing: 6
                Item {
                    width: parent.width
                    height: 34
                    Symbol {
                        id: fehltZeichen
                        anchors.verticalCenter: parent.verticalCenter
                        name: "block"
                        color: Optik.warnung
                    }
                    Column {
                        anchors.left: fehltZeichen.right
                        anchors.leftMargin: 10
                        anchors.right: alleErneut.left
                        anchors.rightMargin: 10
                        anchors.verticalCenter: parent.verticalCenter
                        Schrift {
                            width: parent.width
                            text: fehltKarte.liste.length === 1 ? Sprache.t("1 Titel nicht gefunden", "1 song not found") : Sprache.t(fehltKarte.liste.length + " Titel nicht gefunden", fehltKarte.liste.length + " songs not found")
                            font.weight: Font.Medium
                        }
                        Schrift {
                            width: parent.width
                            text: Sprache.t("Übersprungen – der Rest lädt weiter.", "Skipped – everything else keeps downloading.")
                            leise: true
                            groesse: Optik.klein
                        }
                    }
                    Knopf {
                        id: alleErneut
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        height: 32
                        symbol: "refresh"
                        text: Sprache.t("Alle erneut suchen", "Search all again")
                        onGedrueckt: Ansicht.erneut("")
                    }
                }
                Repeater {
                    model: fehltKarte.alle ? fehltKarte.liste : fehltKarte.liste.slice(0, 4)
                    Item {
                        id: fz
                        required property var modelData
                        width: parent.width
                        height: 48
                        Cover {
                            id: fzBild
                            anchors.verticalCenter: parent.verticalCenter
                            width: 36
                            height: 36
                            radius: 8
                            mass: 300
                            cover: fz.modelData.cover ?? ""
                            symbol: "music_note"
                            opacity: 0.6
                        }
                        Column {
                            anchors.left: fzBild.right
                            anchors.leftMargin: 10
                            anchors.right: fzKnoepfe.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 1
                            Schrift {
                                width: parent.width
                                text: fz.modelData.titel + " · " + fz.modelData.kuenstler
                            }
                            Schrift {
                                width: parent.width
                                text: Sprache.t(fz.modelData.grund || "Nicht verfügbar", fz.modelData.reason || "Not available")
                                color: Optik.warnung
                                groesse: Optik.klein
                            }
                        }
                        Row {
                            id: fzKnoepfe
                            anchors.right: parent.right
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 4
                            Knopf {
                                width: 32
                                height: 32
                                flach: true
                                symbol: "refresh"
                                Accessible.name: Sprache.t("Erneut suchen", "Search again")
                                onGedrueckt: Ansicht.erneut(fz.modelData.id)
                            }
                            Knopf {
                                visible: fz.modelData.quelle === "netz"
                                width: 32
                                height: 32
                                flach: true
                                symbol: "swap_horiz"
                                Accessible.name: Sprache.t("Andere Quelle wählen", "Choose another source")
                                onGedrueckt: Ansicht.quelleWahl?.zeige(fz.modelData)
                            }
                            Knopf {
                                width: 32
                                height: 32
                                flach: true
                                symbol: "close"
                                Accessible.name: Sprache.t("Nicht mehr laden", "Stop trying")
                                onGedrueckt: Bibliothek.tue("offline_loesche", { art: "titel", id: fz.modelData.id })
                            }
                        }
                    }
                }
                Knopf {
                    visible: fehltKarte.liste.length > 4
                    height: 30
                    flach: true
                    symbol: fehltKarte.alle ? "expand_less" : "expand_more"
                    text: fehltKarte.alle ? Sprache.t("Weniger zeigen", "Show less") : Sprache.t("Alle " + fehltKarte.liste.length + " zeigen", "Show all " + fehltKarte.liste.length)
                    onGedrueckt: fehltKarte.alle = !fehltKarte.alle
                }
            }
        }
        // Einstellungen zum Offline-Hören: kurz und klar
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
                    titel: Sprache.t("Favoriten immer offline", "Keep favourites offline")
                    text: Sprache.t("Lädt Titel mit Herz von selbst und macht Platz, wenn die Grenze erreicht ist.", "Downloads hearted songs by itself and makes room when the limit is reached.")
                    Schalter {
                        an: Einstellungen.wert("musik.favoritenOffline", false)
                        name: Sprache.t("Favoriten immer offline", "Keep favourites offline")
                        onUmgeschaltet: neu => Einstellungen.setze("musik.favoritenOffline", neu)
                    }
                }
                Option {
                    width: parent.width
                    titel: Sprache.t("Nur Heruntergeladenes zeigen", "Show downloads only")
                    text: Sprache.t("Wie ohne Netz – spart Datenvolumen unterwegs.", "As if offline – saves data on the go.")
                    Schalter {
                        an: Einstellungen.wert("musik.nurOffline", false)
                        name: Sprache.t("Nur Heruntergeladenes zeigen", "Show downloads only")
                        onUmgeschaltet: neu => Einstellungen.setze("musik.nurOffline", neu)
                    }
                }
                Option {
                    width: parent.width
                    titel: Sprache.t("Platz höchstens", "Space limit")
                    Auswahl {
                        werte: [5, 10, 20, 50, 100].map(g => [g, g + " GB"])
                        wert: Einstellungen.wert("musik.platz", 20)
                        onGewaehlt: neu => Einstellungen.setze("musik.platz", neu)
                    }
                }
                Option {
                    width: parent.width
                    titel: Sprache.t("Qualität beim Laden", "Download quality")
                    Auswahl {
                        werte: [["original", Sprache.t("Original", "Original")], ["320", "320 kbit/s"], ["192", "192"], ["128", "128"]]
                        wert: Einstellungen.wert("musik.ladenQualitaet", "original")
                        onGewaehlt: neu => Einstellungen.setze("musik.ladenQualitaet", neu)
                    }
                }
            }
        }
        Item {
            width: parent.width
            height: 30
            visible: wurzel.d.alben.length > 0
            Schrift {
                anchors.verticalCenter: parent.verticalCenter
                text: Sprache.t("Heruntergeladen", "Downloaded")
                groesse: Optik.gross + 5
                font.weight: Font.Bold
            }
            Knopf {
                anchors.right: parent.right
                height: 30
                flach: true
                symbol: "delete"
                text: Sprache.t("Alles löschen", "Remove all")
                onGedrueckt: Ansicht.frage.frage(Sprache.t("Alle Downloads löschen?", "Remove all downloads?"), Sprache.t("Die Dateien verschwinden von diesem Computer (" + Bibliothek.groesse(wurzel.l.belegt ?? 0) + "). Auf dem Server bleibt alles.", "The files are removed from this computer (" + Bibliothek.groesse(wurzel.l.belegt ?? 0) + "). Everything stays on the server."), Sprache.t("Alles löschen", "Remove all"), true, () => Bibliothek.tue("offline_loesche", { art: "alles" }))
            }
        }
        Column {
            width: parent.width
            spacing: 4
            Repeater {
                model: wurzel.d.alben
                Item {
                    id: zeile
                    required property var modelData
                    width: parent.width
                    height: 62
                    Rectangle {
                        anchors.fill: parent
                        radius: Math.min(14, Optik.kartenRundung)
                        color: maus.containsMouse ? Optik.beruehrt : "transparent"
                    }
                    MouseArea {
                        id: maus
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: Ansicht.oeffne("album", zeile.modelData.id)
                    }
                    Cover {
                        x: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 46
                        height: 46
                        cover: Bibliothek.cover(zeile.modelData.cover ?? "", 300)
                    }
                    Column {
                        x: 68
                        width: parent.width - 260
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2
                        Schrift {
                            width: parent.width
                            text: zeile.modelData.name
                            font.weight: Font.Medium
                        }
                        Schrift {
                            width: parent.width
                            text: zeile.modelData.kuenstler + (zeile.modelData.auto ? Sprache.t(" · Favoriten", " · favourites") : "")
                            leise: true
                            groesse: Optik.klein
                        }
                    }
                    Schrift {
                        anchors.right: weg.left
                        anchors.rightMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        text: (zeile.modelData.da < zeile.modelData.anzahl ? zeile.modelData.da + " / " + zeile.modelData.anzahl + " · " : "") + Bibliothek.groesse(zeile.modelData.groesse ?? 0)
                        leise: true
                        font.features: ({ tnum: 1 })
                    }
                    Knopf {
                        id: weg
                        anchors.right: parent.right
                        anchors.rightMargin: 8
                        anchors.verticalCenter: parent.verticalCenter
                        width: 34
                        height: 34
                        flach: true
                        symbol: "delete"
                        Accessible.name: Sprache.t("Download löschen", "Remove download")
                        onGedrueckt: Bibliothek.tue("offline_loesche", { art: "album", id: zeile.modelData.id })
                    }
                }
            }
        }
        Leer {
            visible: wurzel.d.alben.length === 0
            anchors.horizontalCenter: parent.horizontalCenter
            symbol: "download_for_offline"
            titel: Sprache.t("Noch nichts heruntergeladen", "Nothing downloaded yet")
            text: Sprache.t("Bei Album, Liste oder Titel auf „Herunterladen“ tippen. Dann läuft die Musik auch ohne Netz.", "Tap “Download” on an album, playlist or song. Then it also plays without a network.")
        }
    }
}
