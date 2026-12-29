import QtQuick
import QtQuick.Controls
import qs.dienste
import qs.bausteine

// Jetzt hören: Begrüßung mit Schnellstart, Zuletzt gehört, Weiterhören, Neu, Favoriten, Oft gehört,
// Zufallsalben (erst ab 12 Alben) – alle Kacheln gleich groß.
Flickable {
    id: wurzel

    property var daten: ({})
    readonly property int kachel: width > 700 ? 176 : 140
    // Tageszeit nur beim Laden bestimmen – kein Zeitgeber, der im Hintergrund läuft.
    property int stunde: 12
    readonly property var zuletzt: Einstellungen.wert("musik.zuletztGehoert", true) ? (daten.zuletzt ?? []) : []

    function lade() {
        stunde = new Date().getHours();
        Bibliothek.rufe("start", {}, o => {
            if (o.fehler === undefined)
                daten = o;
        });
    }
    function zahl(n, de1, de, en1, en) {
        return n === 1 ? Sprache.t("1 " + de1, "1 " + en1) : Number(n).toLocaleString(Sprache.gebiet, "f", 0) + " " + Sprache.t(de, en);
    }
    Component.onCompleted: if (Bibliothek.bereit)
        lade()
    Connections {
        target: Bibliothek
        function onVersionChanged() {
            wurzel.lade();
        }
        function onBereitChanged() {
            wurzel.lade();
        }
    }

    clip: true
    contentHeight: spalte.height + 40
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar {}

    Column {
        id: spalte
        x: 24
        y: 6
        width: wurzel.width - 48
        spacing: 26

        // Begrüßung: Tageszeit, was in der Sammlung ist, und ein Klick zum Losspielen.
        Column {
            width: parent.width
            spacing: 4
            visible: Einstellungen.wert("musik.startKopf", true) && (wurzel.daten.gesamt ?? 0) > 0
            Schrift {
                width: parent.width
                stufe: "grosstitel"
                text: wurzel.stunde < 5 ? Sprache.t("Gute Nacht", "Good night") : wurzel.stunde < 11 ? Sprache.t("Guten Morgen", "Good morning") : wurzel.stunde < 18 ? Sprache.t("Hallo", "Hello") : Sprache.t("Guten Abend", "Good evening")
            }
            Schrift {
                width: parent.width
                stufe: "klein"
                text: [wurzel.zahl(wurzel.daten.gesamt ?? 0, "Titel", "Titel", "song", "songs"), wurzel.zahl(wurzel.daten.alben ?? 0, "Album", "Alben", "album", "albums"), wurzel.zahl(wurzel.daten.kuenstler ?? 0, "Künstler", "Künstler", "artist", "artists")].join("  ·  ")
            }
            Item {
                width: 1
                height: 10
            }
            Flow {
                width: parent.width
                spacing: 8
                Knopf {
                    height: 38
                    aktiv: true
                    symbol: "shuffle"
                    text: Sprache.t("Alles zufällig", "Shuffle all")
                    onGedrueckt: Bibliothek.spiele({ art: "alle", zufall: true })
                }
                // Steht etwas angehalten in der Schlange: dort weiter, mit Namen.
                Knopf {
                    visible: Bibliothek.titel !== null && !Bibliothek.laeuft && Bibliothek.titel.quelle !== "radio"
                    height: 38
                    symbol: "play_arrow"
                    readonly property string name: Bibliothek.titel?.titel ?? ""
                    text: Sprache.t("Weiter: ", "Resume: ") + (name.length > 36 ? name.slice(0, 35) + "…" : name)
                    onGedrueckt: Bibliothek.taste("umschalten")
                }
                Knopf {
                    visible: (wurzel.daten.favoriten ?? []).length > 0
                    height: 38
                    symbol: "favorite"
                    text: Sprache.t("Favoriten", "Favourites")
                    onGedrueckt: Bibliothek.spiele({ art: "favoriten" })
                }
                Knopf {
                    height: 38
                    symbol: "explore"
                    text: Sprache.t("Entdecken", "Discover")
                    onGedrueckt: Ansicht.waehle("entdecken")
                }
            }
        }
        // Zuletzt gehört: einzelne Titel, zwei Spalten wie die Favoriten.
        Column {
            width: parent.width
            spacing: 8
            visible: wurzel.zuletzt.length > 0
            Schrift {
                height: 28
                stufe: "ueberschrift"
                font.weight: Font.Bold
                text: Sprache.t("Zuletzt gehört", "Recently played")
            }
            Grid {
                width: parent.width
                columns: width > 760 ? 2 : 1
                columnSpacing: 12
                Repeater {
                    model: wurzel.zuletzt
                    TitelZeile {
                        required property var modelData
                        required property int index
                        width: (parent.width - (parent.columns - 1) * 12) / parent.columns
                        titel: modelData
                        onSpielen: Bibliothek.spiele({ titel: wurzel.zuletzt.map(t => t.id), ab: index })
                        onMenue: (x, y) => Ansicht.titelMenue(this, x, y, modelData)
                    }
                }
            }
        }
        Regal {
            width: parent.width
            titel: Sprache.t("Weiterhören", "Jump back in")
            alben: wurzel.daten.weiter ?? []
            kachel: wurzel.kachel
        }
        Regal {
            width: parent.width
            titel: Sprache.t("Neu", "New")
            alben: wurzel.daten.neu ?? []
            kachel: wurzel.kachel
            mehrText: Sprache.t("Alle Alben", "All albums")
            onMehr: Ansicht.waehle("alben")
        }
        Column {
            width: parent.width
            spacing: 8
            visible: (wurzel.daten.favoriten ?? []).length > 0
            Item {
                width: parent.width
                height: 28
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    text: Sprache.t("Favoriten", "Favourites")
                    stufe: "ueberschrift"
                    font.weight: Font.Bold
                }
                Knopf {
                    anchors.right: parent.right
                    height: 28
                    flach: true
                    symbol: "play_arrow"
                    text: Sprache.t("Alle abspielen", "Play all")
                    onGedrueckt: Bibliothek.spiele({ art: "favoriten" })
                }
            }
            Grid {
                width: parent.width
                columns: width > 760 ? 2 : 1
                columnSpacing: 12
                Repeater {
                    model: wurzel.daten.favoriten ?? []
                    TitelZeile {
                        required property var modelData
                        required property int index
                        width: (parent.width - (parent.columns - 1) * 12) / parent.columns
                        titel: modelData
                        albumZeigen: false
                        onSpielen: Bibliothek.spiele({ titel: (wurzel.daten.favoriten ?? []).map(t => t.id), ab: index })
                        onMenue: (x, y) => Ansicht.titelMenue(this, x, y, modelData)
                    }
                }
            }
        }
        Regal {
            width: parent.width
            titel: Sprache.t("Oft gehört", "Most played")
            alben: wurzel.daten.oft ?? []
            kachel: wurzel.kachel
        }
        Regal {
            width: parent.width
            titel: Sprache.t("Zufällig entdecken", "Discover")
            alben: wurzel.daten.zufall ?? []
            kachel: wurzel.kachel
            mehrText: Sprache.t("Neu mischen", "Shuffle again")
            onMehr: wurzel.lade()
        }
    }
}
