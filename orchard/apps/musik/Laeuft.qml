import QtQuick
import qs.dienste
import qs.bausteine
import qs.module.musik

// „Läuft gerade" als Vollbild: unscharf vergrößertes Cover als Grund, großes Cover, Knöpfe – daneben
// Liedtext oder Warteschlange. Die Seitenleiste des Fensters weicht solange (musik.qml).
Item {
    id: wurzel

    readonly property var t: Bibliothek.titel
    readonly property var s: Bibliothek.stand
    readonly property bool breit: width >= 760
    // Leere Schlange: ein ruhiger Leerzustand statt „Nichts läuft“ mit voller Zeitleiste, „Live“ und „Kein Liedtext“.
    readonly property bool nichts: t === null
    // Schmal teilen sich Cover, Liedtext und Warteschlange einen Platz.
    property string schmal: Ansicht.laeuftReiter === "schlange" || Ansicht.laeuftReiter === "angaben" ? Ansicht.laeuftReiter : "laeuft"
    readonly property string reiter: breit ? Ansicht.laeuftReiter : schmal
    Component.onCompleted: Bibliothek.gebraucht++
    Component.onDestruction: Bibliothek.gebraucht--

    CoverHauch {
        anchors.fill: parent
        radius: Optik.kartenRundung
        cover: Bibliothek.cover(wurzel.t?.cover ?? "", 300)
        staerke: 0.75
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onWheel: e => e.accepted = true
    }

    // Linke Hälfte: die Hauptsache
    Item {
        id: buehne
        visible: !wurzel.nichts && (wurzel.breit || wurzel.reiter === "laeuft")
        x: 24
        y: wurzel.breit ? 0 : umschalter.height + 18
        width: wurzel.breit ? Math.min(420, parent.width * 0.46) : parent.width - 48
        height: parent.height - y
        Column {
            anchors.centerIn: parent
            width: parent.width
            spacing: 6
            Cover {
                anchors.horizontalCenter: parent.horizontalCenter
                // In flachen Fenstern weicht das Cover, die Knöpfe bleiben.
                readonly property real kante: Math.min(parent.width * 0.86, buehne.height - 290, 320)
                visible: kante >= 150
                width: visible ? kante : 0
                height: visible ? kante : 0
                radius: 12
                mass: 600
                cover: wurzel.t?.cover ?? ""
                symbol: wurzel.t?.quelle === "radio" ? "radio" : "music_note"
            }
            Item {
                width: 1
                height: 8
            }
            Schrift {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: wurzel.t?.titel ?? Sprache.t("Nichts läuft", "Nothing playing")
                stufe: "titel"
            }
            Schrift {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: (wurzel.t?.kuenstler ?? "") + (wurzel.t?.album ? "  ·  " + wurzel.t.album : "")
                groesse: 15
                color: Optik.akzent
                MouseArea {
                    anchors.fill: parent
                    enabled: (wurzel.t?.album_id ?? "") !== ""
                    cursorShape: Qt.PointingHandCursor
                    onClicked: Ansicht.oeffne("album", wurzel.t.album_id)
                }
            }
            Item {
                width: 1
                height: 6
            }
            Zeitleiste {
                width: parent.width
                height: 44
                ort: Bibliothek.ort
                laenge: Bibliothek.laenge
                laeuft: Bibliothek.laeuft
                springbar: wurzel.t !== null && wurzel.t.quelle !== "radio"
                onGesprungen: s => Bibliothek.tue("springe", { s: s })
            }
            Steuerknoepfe {
                anchors.horizontalCenter: parent.horizontalCenter
                gross: 56
            }
            Item {
                width: 1
                height: 4
            }
            // Leise Zeile: Favorit, Bewertung, Einschlafen, Lautstärke
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 6
                Herz {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: wurzel.t !== null && wurzel.t.quelle !== "radio"
                    ziel: wurzel.t?.id ?? ""
                    an: (wurzel.t?.favorit ?? 0) === 1
                }
                Row {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: wurzel.t !== null && wurzel.t.quelle !== "radio"
                    Repeater {
                        model: 5
                        Symbol {
                            required property int index
                            name: "star"
                            voll: index < (wurzel.t?.bewertung ?? 0)
                            groesse: 16
                            color: voll ? Optik.akzent : Optik.leise
                            Accessible.ignored: false
                            Accessible.role: Accessible.Button
                            Accessible.name: Sprache.t((index + 1) + " Sterne", (index + 1) + " stars")
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -3
                                onClicked: Bibliothek.tue("bewertung", { id: wurzel.t.id, w: (wurzel.t.bewertung ?? 0) === parent.index + 1 ? 0 : parent.index + 1 })
                            }
                        }
                    }
                }
                Knopf {
                    anchors.verticalCenter: parent.verticalCenter
                    height: 32
                    flach: (wurzel.s.schlaf ?? 0) === 0
                    aktiv: (wurzel.s.schlaf ?? 0) > 0
                    symbol: "bedtime"
                    text: (wurzel.s.schlaf ?? 0) > 0 ? Math.ceil(wurzel.s.schlaf / 60) + " min" : ""
                    Accessible.name: Sprache.t("Einschlafen", "Sleep timer")
                    onGedrueckt: Ansicht.menue.zeige(this, 0, height + 4, [0, 15, 30, 45, 60, 90].map(m => ({ symbol: m === 0 ? "close" : "bedtime", text: m === 0 ? Sprache.t("Aus", "Off") : Sprache.t("In " + m + " Minuten anhalten", "Stop in " + m + " minutes"), tun: () => Bibliothek.tue("schlaf", { minuten: m }) })))
                }
                Regler {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 130
                    height: 28
                    symbol: wert < 0.01 ? "volume_off" : "volume_up"
                    name: Sprache.t("Lautstärke", "Volume")
                    wert: (wurzel.s.lautstaerke ?? 80) / 100
                    onBewegt: v => Bibliothek.tue("lautstaerke", { w: Math.round(v * 100) })
                }
            }
        }
    }

    // Rechte Hälfte: Liedtext oder Warteschlange
    Umschalter {
        id: umschalter
        visible: !wurzel.nichts
        x: wurzel.breit ? buehne.x + buehne.width + 32 : 24
        y: 6
        wahlen: (wurzel.breit ? [] : [{ id: "laeuft", text: Sprache.t("Läuft", "Playing"), symbol: "album" }]).concat([{ id: "liedtext", text: Sprache.t("Liedtext", "Lyrics"), symbol: "lyrics" }, { id: "schlange", text: Sprache.t("Als Nächstes", "Up next"), symbol: "queue_music" }, { id: "angaben", text: Sprache.t("Angaben", "Details"), symbol: "info" }])
        wahl: !wurzel.breit || wurzel.reiter !== "laeuft" ? wurzel.reiter : "liedtext"
        onGewaehlt: id => {
            wurzel.schmal = id;
            if (id !== "laeuft")
                Ansicht.laeuftReiter = id;
        }
    }
    Item {
        visible: !wurzel.nichts && (wurzel.reiter !== "laeuft" || wurzel.breit)
        x: umschalter.x
        y: umschalter.y + umschalter.height + 14
        width: parent.width - x - 20
        height: parent.height - y - 8
        Loader {
            anchors.fill: parent
            active: wurzel.reiter !== "schlange" && wurzel.reiter !== "angaben"
            sourceComponent: Mitlesen {}
        }
        Loader {
            anchors.fill: parent
            active: wurzel.reiter === "angaben"
            sourceComponent: Angaben {}
        }
        Loader {
            anchors.fill: parent
            active: wurzel.reiter === "schlange"
            sourceComponent: Schlange {}
        }
    }
    Leer {
        anchors.centerIn: parent
        visible: wurzel.nichts
        symbol: "queue_music"
        titel: Sprache.t("Gerade läuft nichts", "Nothing is playing")
        text: Sprache.t("Wähle ein Album, eine Playlist oder einen Sender – oder misch einfach alles.", "Pick an album, a playlist or a station – or just shuffle everything.")
        Knopf {
            height: 38
            aktiv: true
            symbol: "shuffle"
            text: Sprache.t("Alles zufällig", "Shuffle all")
            onGedrueckt: Bibliothek.spiele({ art: "alle", zufall: true })
        }
    }
}
