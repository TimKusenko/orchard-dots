import QtQuick
import QtQuick.Controls
import qs.dienste
import qs.bausteine

// Eine Suche über alles: zuerst die eigene Mediathek (Dateien und eigene Server, sofort beim Tippen),
// darunter der Musikkatalog im Netz (Liedangaben und Cover aus dem Katalog, Ton von YouTube).
Flickable {
    id: wurzel

    property string text: Ansicht.suche
    property var e: ({ titel: [], alben: [], kuenstler: [] })
    property var n: ({ titel: [], alben: [], kuenstler: [], oben: null })
    property bool netzSucht: false
    property bool netzFehler: false
    property bool netzAus: false
    // Spotify (wenn verbunden): eigene Reihe zwischen Mediathek und Netz
    property var sp: ({ titel: [], alben: [], kuenstler: [], listen: [], oben: null })
    property bool spSucht: false
    property int _ns: 0
    readonly property bool spAn: Bibliothek.spotifyDa && Einstellungen.wert("spotify.suche", true)
    readonly property int spZahl: spAn ? sp.titel.length + sp.alben.length + sp.kuenstler.length + sp.listen.length : 0
    property bool alleTitel: false
    property int _n: 0
    property int _nn: 0
    readonly property bool breit: width >= 820
    readonly property int lokalZahl: e.titel.length + e.alben.length + e.kuenstler.length
    // Was schon in der Mediathek steht, nicht doppelt zeigen.
    readonly property var netzTitel: {
        const da = new Set(e.titel.map(t => t.id));
        return (n.titel ?? []).filter(t => !da.has(t.id));
    }
    readonly property var obenTitel: breit ? netzTitel.filter(t => t.id !== n.oben?.id).slice(0, 4) : []
    readonly property var restTitel: netzTitel.filter(t => t.id !== n.oben?.id && !obenTitel.some(o => o.id === t.id)).slice(0, alleTitel ? 30 : (breit ? 6 : 8))
    readonly property int netzZahl: netzTitel.length + (n.alben ?? []).length + (n.kuenstler ?? []).length

    onTextChanged: {
        alleTitel = false;
        warte.restart();
        netzWarte.restart();
    }
    Timer {
        id: warte
        interval: 120
        onTriggered: {
            const k = ++wurzel._n;
            Bibliothek.rufe("suche", { q: wurzel.text }, o => {
                if (k === wurzel._n && o.fehler === undefined)
                    wurzel.e = o;
            });
        }
    }
    // Das Netz erst fragen, wenn man kurz aufhört zu tippen.
    Timer {
        id: netzWarte
        interval: 450
        onTriggered: {
            const q = wurzel.text.trim();
            const k = ++wurzel._nn;
            if (q.length < 2) {
                ++wurzel._ns; // späte Spotify-Antworten der alten Suche verwerfen
                wurzel.n = { titel: [], alben: [], kuenstler: [], oben: null };
                wurzel.sp = { titel: [], alben: [], kuenstler: [], listen: [], oben: null };
                wurzel.netzSucht = false;
                wurzel.spSucht = false;
                return;
            }
            if (wurzel.spAn) {
                const ks = ++wurzel._ns;
                wurzel.spSucht = true;
                Bibliothek.rufe("sp_suche", { q: q }, o => {
                    if (ks !== wurzel._ns)
                        return;
                    wurzel.spSucht = false;
                    wurzel.sp = o.fehler === undefined ? o : { titel: [], alben: [], kuenstler: [], listen: [], oben: null };
                });
            }
            wurzel.netzSucht = true;
            wurzel.netzFehler = false;
            Bibliothek.rufe("netzsuche", { q: q }, o => {
                if (k !== wurzel._nn)
                    return;
                wurzel.netzSucht = false;
                wurzel.netzAus = o.aus === true;
                if (o.fehler !== undefined) {
                    wurzel.netzFehler = true;
                    wurzel.n = { titel: [], alben: [], kuenstler: [], oben: null }; // keine Treffer der vorigen Suche stehen lassen
                } else
                    wurzel.n = o;
            });
        }
    }

    clip: true
    contentHeight: spalte.height + 40
    boundsBehavior: Flickable.StopAtBounds
    ScrollBar.vertical: ScrollBar {}

    component Ueberschrift: Schrift {
        groesse: Optik.gross + 5
        font.weight: Font.Bold
    }
    component Abschnitt: Schrift {
        leise: true
        groesse: Optik.klein
        font.letterSpacing: 1.2
        font.weight: Font.DemiBold
    }

    Column {
        id: spalte
        x: 24
        y: 4
        width: wurzel.width - 48
        spacing: 22

        // ---- Eigene Mediathek ----
        Abschnitt {
            visible: wurzel.lokalZahl > 0
            text: Sprache.t("IN DEINER MEDIATHEK", "IN YOUR LIBRARY")
        }
        Column {
            visible: wurzel.e.titel.length > 0
            width: parent.width
            spacing: 2
            Repeater {
                model: wurzel.e.titel.slice(0, wurzel.netzZahl > 0 ? 5 : 30)
                TitelZeile {
                    required property var modelData
                    required property int index
                    width: parent.width
                    titel: modelData
                    onSpielen: Bibliothek.spiele({ titel: wurzel.e.titel.map(t => t.id), ab: index })
                    onMenue: (x, y) => Ansicht.titelMenue(this, x, y, modelData)
                }
            }
        }
        Regal {
            width: parent.width
            titel: Sprache.t("Künstler", "Artists")
            alben: wurzel.e.kuenstler
            art: "kuenstler"
            kachel: 104
        }
        Regal {
            width: parent.width
            titel: Sprache.t("Alben", "Albums")
            alben: wurzel.e.alben
            kachel: 140
        }

        // ---- Spotify ----
        Item {
            visible: wurzel.lokalZahl > 0 && (wurzel.spZahl > 0 || (wurzel.spAn && wurzel.spSucht))
            width: parent.width
            height: 18
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Optik.kartenLinie
            }
        }
        Abschnitt {
            visible: wurzel.spZahl > 0 || (wurzel.spAn && wurzel.spSucht)
            text: Sprache.t("BEI SPOTIFY", "ON SPOTIFY")
        }
        Sucht {
            visible: wurzel.spAn && wurzel.spSucht && wurzel.spZahl === 0
            text: Sprache.t("Suche bei Spotify …", "Searching Spotify …")
        }
        Flow {
            visible: wurzel.spZahl > 0
            width: parent.width
            spacing: 24
            Column {
                visible: wurzel.sp.oben !== null && wurzel.sp.oben !== undefined
                width: wurzel.breit ? 340 : parent.width
                spacing: 12
                Ueberschrift {
                    text: Sprache.t("Bester Treffer", "Top result")
                }
                BesterTreffer {
                    width: parent.width
                    height: 236
                    eintrag: wurzel.sp.oben ?? null
                    titelListe: wurzel.sp.titel
                }
            }
            Column {
                visible: wurzel.sp.titel.length > 0
                width: wurzel.breit && wurzel.sp.oben ? parent.width - 364 : parent.width
                spacing: 12
                Ueberschrift {
                    text: Sprache.t("Titel", "Songs")
                }
                Column {
                    width: parent.width
                    spacing: 2
                    Repeater {
                        model: wurzel.sp.titel.slice(0, wurzel.alleTitel ? 10 : (wurzel.breit && wurzel.sp.oben ? 4 : 5))
                        TitelZeile {
                            required property var modelData
                            required property int index
                            width: parent.width
                            titel: modelData
                            onSpielen: Bibliothek.spiele({ titel: wurzel.sp.titel.map(t => t.id), ab: index })
                            onMenue: (x, y) => Ansicht.titelMenue(this, x, y, modelData)
                        }
                    }
                }
            }
        }
        Regal {
            visible: wurzel.spAn && alben.length > 0
            width: parent.width
            titel: Sprache.t("Künstler", "Artists")
            alben: wurzel.sp.kuenstler
            art: "kuenstler"
            kachel: 120
        }
        Regal {
            visible: wurzel.spAn && alben.length > 0
            width: parent.width
            titel: Sprache.t("Alben und Singles", "Albums and singles")
            alben: wurzel.sp.alben
            kachel: 150
        }
        Regal {
            visible: wurzel.spAn && alben.length > 0
            width: parent.width
            titel: Sprache.t("Playlists", "Playlists")
            alben: wurzel.sp.listen
            art: "liste"
            kachel: 150
        }

        // ---- Im Netz ----
        Item {
            visible: (wurzel.lokalZahl > 0 || wurzel.spZahl > 0) && (wurzel.netzZahl > 0 || wurzel.netzSucht)
            width: parent.width
            height: 18
            Rectangle {
                anchors.bottom: parent.bottom
                width: parent.width
                height: 1
                color: Optik.kartenLinie
            }
        }
        Abschnitt {
            visible: wurzel.netzZahl > 0 || wurzel.netzSucht
            text: Sprache.t("IM NETZ", "ON THE WEB")
        }
        Sucht {
            visible: wurzel.netzSucht && wurzel.netzZahl === 0
            text: Sprache.t("Suche im Musikkatalog …", "Searching the music catalogue …")
        }
        // Bester Treffer und die ersten Titel nebeneinander (schmal: untereinander)
        Flow {
            visible: wurzel.n.oben !== null && wurzel.n.oben !== undefined
            width: parent.width
            spacing: 24
            Column {
                width: wurzel.breit ? 340 : parent.width
                spacing: 12
                Ueberschrift {
                    text: Sprache.t("Bester Treffer", "Top result")
                }
                BesterTreffer {
                    width: parent.width
                    height: 236
                    eintrag: wurzel.n.oben ?? null
                    titelListe: wurzel.netzTitel
                }
            }
            Column {
                visible: wurzel.obenTitel.length > 0
                width: wurzel.breit ? parent.width - 364 : parent.width
                spacing: 12
                Ueberschrift {
                    text: Sprache.t("Titel", "Songs")
                }
                Column {
                    width: parent.width
                    spacing: 2
                    Repeater {
                        model: wurzel.obenTitel
                        TitelZeile {
                            required property var modelData
                            width: parent.width
                            titel: modelData
                            albumZeigen: false
                            onSpielen: Bibliothek.spiele({ titel: wurzel.netzTitel.map(t => t.id), ab: Math.max(0, wurzel.netzTitel.findIndex(t => t.id === modelData.id)) })
                            onMenue: (x, y) => Ansicht.titelMenue(this, x, y, modelData)
                        }
                    }
                }
            }
        }
        Item {
            visible: wurzel.restTitel.length > 0
            width: parent.width
            height: 28
            Ueberschrift {
                anchors.verticalCenter: parent.verticalCenter
                text: wurzel.obenTitel.length > 0 ? Sprache.t("Weitere Titel", "More songs") : Sprache.t("Titel", "Songs")
            }
            Knopf {
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                visible: wurzel.netzTitel.length > wurzel.obenTitel.length + wurzel.restTitel.length || wurzel.alleTitel
                height: 28
                flach: true
                text: wurzel.alleTitel ? Sprache.t("Weniger", "Less") : Sprache.t("Alle zeigen", "Show all")
                onGedrueckt: wurzel.alleTitel = !wurzel.alleTitel
            }
        }
        Column {
            visible: wurzel.restTitel.length > 0
            width: parent.width
            spacing: 2
            Repeater {
                model: wurzel.restTitel
                TitelZeile {
                    required property var modelData
                    width: parent.width
                    titel: modelData
                    onSpielen: Bibliothek.spiele({ titel: wurzel.netzTitel.map(t => t.id), ab: Math.max(0, wurzel.netzTitel.findIndex(t => t.id === modelData.id)) })
                    onMenue: (x, y) => Ansicht.titelMenue(this, x, y, modelData)
                }
            }
        }
        Regal {
            width: parent.width
            titel: Sprache.t("Künstler", "Artists")
            alben: wurzel.n.kuenstler ?? []
            art: "kuenstler"
            kachel: 120
        }
        Regal {
            width: parent.width
            titel: Sprache.t("Alben und Singles", "Albums and singles")
            alben: wurzel.n.alben ?? []
            kachel: 150
        }
        Schrift {
            visible: wurzel.netzZahl > 0
            width: parent.width
            text: Sprache.t("Liedangaben: %1 · Ton: YouTube", "Song details: %1 · Audio: YouTube").arg(wurzel.n.katalog || "MusicBrainz")
            leise: true
            groesse: Optik.klein
            opacity: 0.7
        }

        // ---- Nichts / Hinweise ----
        Leer {
            visible: wurzel.lokalZahl + wurzel.netzZahl + wurzel.spZahl === 0 && !wurzel.netzSucht && !wurzel.spSucht && wurzel.text.trim().length > 0
            anchors.horizontalCenter: parent.horizontalCenter
            symbol: wurzel.netzFehler ? "cloud_off" : "search_off"
            titel: Sprache.t("Nichts gefunden", "Nothing found")
            text: wurzel.netzAus ? Sprache.t("Die Suche im Netz ist ausgeschaltet (Einstellungen → Musik).", "Searching the web is turned off (Settings → Music).") : wurzel.netzFehler ? Sprache.t("Der Musikkatalog ist gerade nicht erreichbar. Ist das Netz da?", "The music catalogue cannot be reached right now. Is the network up?") : Bibliothek.ohneNetz ? Sprache.t("Ohne Netz suchst du nur im Heruntergeladenen.", "Without a network you only search your downloads.") : Sprache.t("Versuch es mit einem anderen Namen oder nur dem Künstler.", "Try another name or just the artist.")
        }
    }
}
