import QtQuick
import QtQuick.Controls
import qs.dienste
import qs.bausteine
import qs.module.musik

// Album, Künstler oder Liste: großes Cover, eine klare Hauptsache (Abspielen), darunter die Titel.
Item {
    id: wurzel

    property string art: "album"
    property string kennung: ""
    property var d: null
    readonly property var titel: art === "kuenstler" ? (d?.beliebt ?? []) : (d?.titel ?? [])
    readonly property int offline: titel.filter(t => t.offline === "da").length
    readonly property int fehlt: titel.filter(t => t.offline === "fehlt").length // nicht gefunden, beim Laden übersprungen
    readonly property bool lokal: (d?.quelle ?? "") === "lokal"
    readonly property bool netz: kennung.startsWith("n")
    readonly property bool spotify: kennung.startsWith("sp:") // kein Herunterladen (Kopierschutz, Nutzungsbedingungen)
    property var angaben: ({}) // Songwriter, Komponist, Produzent, Label (MusicBrainz), nur bei Alben aus dem Netz
    readonly property bool schmal: width < 700
    // Alben mit mehreren CDs bekommen eine Überschrift je CD, sonst fängt die Nummerierung scheinbar grundlos neu an
    readonly property bool mehrereCds: art === "album" && titel.some(t => (t.scheibe || 1) > 1)
    // Lange Listen (Playlists mit Tausenden Titeln) nicht auf einmal bauen: erst ein Stück, beim Scrollen mehr.
    // Ein ListModel wächst, ohne dass schon gebaute Zeilen neu entstehen.
    readonly property int stueck: 120
    function zeilenNeu() {
        zeilenModell.clear();
        mehrZeilen();
    }
    function mehrZeilen() {
        const von = zeilenModell.count, bis = Math.min(titel.length, von + stueck);
        for (let i = von; i < bis; i++)
            zeilenModell.append({ i: i });
    }
    onTitelChanged: zeilenNeu()
    ListModel {
        id: zeilenModell
    }

    function lade() {
        const k = kennung;
        Bibliothek.rufe(art === "liste" ? "listeninhalt" : art, { id: kennung }, o => {
            if (!wurzel || k !== wurzel.kennung)
                return;
            if (o.fehler === undefined)
                d = o;
            else if (o.art === "fehlt")
                Ansicht.zurueck();
            else if (wurzel.d === null)
                Bibliothek.melde(Sprache.t(o.fehler, o.error), false);
        });
    }
    function ladeAngaben() {
        angaben = {};
        if (!netz || art !== "album")
            return;
        const k = kennung;
        Bibliothek.rufe("angaben", { art: "album", id: kennung }, o => {
            if (wurzel && k === wurzel.kennung && o.fehler === undefined)
                wurzel.angaben = o.album ?? {};
        });
    }
    onKennungChanged: {
        d = null;
        lade();
        ladeAngaben();
    }
    Connections {
        target: Bibliothek
        function onVersionChanged() {
            wurzel.lade();
        }
        function onBereitChanged() {
            if (Bibliothek.bereit)
                wurzel.lade();
        }
    }

    Sucht {
        anchors.centerIn: parent
        visible: wurzel.d === null
        text: Sprache.t("Wird geladen …", "Loading …")
    }
    CoverHauch {
        anchors.fill: parent
        anchors.leftMargin: 10
        anchors.rightMargin: 10
        radius: Optik.kartenRundung
        cover: Bibliothek.cover(wurzel.d?.cover ?? "", 300)
        staerke: 0.3
    }
    Flickable {
    anchors.fill: parent
    clip: true
    contentHeight: spalte.height + 40
    boundsBehavior: Flickable.StopAtBounds
    onContentYChanged: if (zeilenModell.count < wurzel.titel.length && contentY + height > contentHeight - 1500)
        wurzel.mehrZeilen()
    ScrollBar.vertical: ScrollBar {}
    Column {
        id: spalte
        x: 24
        y: 18
        width: wurzel.width - 48
        spacing: 22

        Row {
            width: parent.width
            spacing: 24
            Cover {
                id: bild
                width: wurzel.schmal ? 150 : 210
                height: width
                mass: 600
                cover: wurzel.d?.cover ?? ""
                rund: wurzel.art === "kuenstler"
                symbol: wurzel.art === "kuenstler" ? "person" : wurzel.art === "liste" ? "queue_music" : "album"
            }
            Column {
                width: parent.width - bild.width - 24
                anchors.bottom: bild.bottom
                spacing: 6
                Schrift {
                    text: wurzel.art === "kuenstler" ? Sprache.t("KÜNSTLER", "ARTIST") : wurzel.art === "liste" ? Sprache.t("WIEDERGABELISTE", "PLAYLIST") : Sprache.t("ALBUM", "ALBUM")
                    stufe: "klein"
                    font.letterSpacing: 1.2
                    font.weight: Font.DemiBold
                }
                Schrift {
                    width: parent.width
                    text: wurzel.d?.name ?? ""
                    stufe: wurzel.schmal ? "titel" : "grosstitel"
                    wrapMode: Text.Wrap
                    maximumLineCount: 2
                }
                Schrift {
                    visible: wurzel.art === "album"
                    text: wurzel.d?.kuenstler ?? ""
                    color: Optik.akzent
                    groesse: Optik.gross + 2
                    font.weight: Font.DemiBold
                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Ansicht.oeffne("kuenstler", wurzel.d.kuenstler_id)
                    }
                }
                Schrift {
                    width: parent.width
                    leise: true
                    text: {
                        const d = wurzel.d;
                        if (!d)
                            return "";
                        if (wurzel.art === "kuenstler") {
                            const na = (d.alben_liste ?? []).length;
                            const t = [na === 1 ? Sprache.t("1 Album", "1 album") : na + Sprache.t(" Alben", " albums")];
                            if (d.fans)
                                t.push(Number(d.fans).toLocaleString(Sprache.gebiet, "f", 0) + Sprache.t(" Fans", " fans"));
                            return t.join(" · ");
                        }
                        const teile = [];
                        if ((d.genres ?? []).length)
                            teile.push(d.genres[0]);
                        if (d.jahr)
                            teile.push(d.jahr);
                        const nt = d.anzahl ?? wurzel.titel.length;
                        teile.push(nt + Sprache.t(" Titel", nt === 1 ? " song" : " songs"));
                        teile.push(Bibliothek.dauer(d.dauer));
                        return teile.join(" · ");
                    }
                }
                Item {
                    width: 1
                    height: 8
                }
                Flow {
                    width: parent.width
                    spacing: 8
                    Knopf {
                        height: 40
                        aktiv: true
                        symbol: "play_arrow"
                        symbolGroesse: 22
                        text: Sprache.t("Abspielen", "Play")
                        onGedrueckt: Bibliothek.spiele({ art: wurzel.art, id: wurzel.kennung })
                    }
                    Knopf {
                        height: 40
                        symbol: "shuffle"
                        text: wurzel.schmal ? "" : Sprache.t("Zufällig", "Shuffle")
                        Accessible.name: Sprache.t("Zufällig", "Shuffle")
                        onGedrueckt: Bibliothek.spiele({ art: wurzel.art, id: wurzel.kennung, zufall: true })
                    }
                    Herz {
                        visible: (wurzel.art !== "liste" || wurzel.spotify) && !wurzel.netz
                        width: 40
                        height: 40
                        ziel: wurzel.kennung
                        an: (wurzel.d?.favorit ?? 0) === 1
                        groesse: 20
                    }
                    Knopf {
                        visible: !wurzel.lokal && !wurzel.spotify && wurzel.art !== "kuenstler"
                        height: 40
                        readonly property bool alle: wurzel.titel.length > 0 && wurzel.offline === wurzel.titel.length
                        symbol: alle ? "download_done" : wurzel.offline > 0 ? "downloading" : "download"
                        text: (alle ? Sprache.t("Auf diesem Computer", "On this computer") : wurzel.offline > 0 ? wurzel.offline + " / " + wurzel.titel.length : Sprache.t("Herunterladen", "Download")) + (wurzel.fehlt > 0 ? Sprache.t(" · " + wurzel.fehlt + " nicht gefunden", " · " + wurzel.fehlt + " not found") : "")
                        onGedrueckt: {
                            if (alle)
                                Ansicht.frage.frage(Sprache.t("Download löschen?", "Remove download?"), (wurzel.netz ? Sprache.t("Die Dateien verschwinden von diesem Computer. Abspielen geht weiter über das Netz.", "The files are removed from this computer. You can still play them over the web.") : Sprache.t("Die Dateien verschwinden von diesem Computer. Auf dem Server bleibt alles.", "The files are removed from this computer. Everything stays on the server.")), Sprache.t("Löschen", "Remove"), true, () => Bibliothek.tue("offline_loesche", { art: wurzel.art, id: wurzel.kennung }));
                            else
                                Ansicht.laden(wurzel.art, wurzel.kennung);
                        }
                    }
                    Knopf {
                        width: 40
                        height: 40
                        symbol: "more_horiz"
                        Accessible.name: Sprache.t("Mehr", "More")
                        onGedrueckt: {
                            const p = [{ symbol: "playlist_play", text: Sprache.t("Als Nächstes", "Play next"), tun: () => Ansicht.einreihen(wurzel.art, wurzel.kennung, true) }, { symbol: "queue_music", text: Sprache.t("Hinten anhängen", "Add to queue"), tun: () => Ansicht.einreihen(wurzel.art, wurzel.kennung, false) }, { symbol: "playlist_add", text: Sprache.t("Zu einer Liste …", "Add to playlist …"), aus: wurzel.art === "liste" || wurzel.spotify, tun: () => Ansicht.listenWahl.zeige(wurzel.titel.map(t => t.id)) }];
                            if (wurzel.art === "liste" && !wurzel.spotify)
                                p.push(null, { symbol: "edit", text: Sprache.t("Umbenennen", "Rename"), tun: () => Ansicht.listenWahl.umbenennen(wurzel.d) }, { symbol: "delete", text: Sprache.t("Liste löschen", "Delete playlist"), gefahr: true, tun: () => Ansicht.frage.frage(Sprache.t("Liste löschen?", "Delete playlist?"), Sprache.t("Die Liste wird auch auf dem Server gelöscht. Die Titel bleiben.", "The playlist is also deleted on the server. The songs stay."), Sprache.t("Löschen", "Delete"), true, () => Bibliothek.tue("liste_loesche", { id: wurzel.kennung }, () => Ansicht.zurueck())) });
                            Ansicht.menue.zeige(this, 0, height + 4, p);
                        }
                    }
                }
            }
        }

        Schrift {
            visible: wurzel.art === "kuenstler" && wurzel.titel.length > 0
            text: Sprache.t("Beliebt", "Popular")
            stufe: "ueberschrift"
            font.weight: Font.Bold
        }
        Column {
            width: parent.width
            spacing: 2
            Repeater {
                model: zeilenModell
                Column {
                    id: eintrag
                    required property int i
                    readonly property var modelData: wurzel.titel[i] ?? ({})
                    readonly property int index: i
                    width: parent.width
                    Schrift {
                        visible: wurzel.mehrereCds && (eintrag.index === 0 || (wurzel.titel[eintrag.index - 1].scheibe || 1) !== (eintrag.modelData.scheibe || 1))
                        x: 8
                        topPadding: eintrag.index === 0 ? 0 : 14
                        bottomPadding: 6
                        text: Sprache.t("CD %1", "Disc %1").arg(eintrag.modelData.scheibe || 1)
                        font.weight: Font.DemiBold
                        leise: true
                    }
                TitelZeile {
                    readonly property var modelData: eintrag.modelData
                    readonly property int index: eintrag.index
                    width: parent.width
                    titel: modelData
                    nummer: wurzel.art === "album" ? (modelData.nr || index + 1) : 0
                    albumZeigen: wurzel.art !== "album"
                    onSpielen: Bibliothek.spiele({ titel: wurzel.titel.map(t => t.id), ab: index })
                    onMenue: (x, y) => Ansicht.titelMenue(this, x, y, modelData, wurzel.art === "liste" && !wurzel.spotify ? [null, { symbol: "arrow_upward", text: Sprache.t("Nach oben", "Move up"), aus: index === 0, tun: () => Bibliothek.tue("liste_aendere", { id: wurzel.kennung, von: index, nach: index - 1 }) }, { symbol: "arrow_downward", text: Sprache.t("Nach unten", "Move down"), aus: index === wurzel.titel.length - 1, tun: () => Bibliothek.tue("liste_aendere", { id: wurzel.kennung, von: index, nach: index + 1 }) }, { symbol: "remove", text: Sprache.t("Aus der Liste nehmen", "Remove from playlist"), gefahr: true, tun: () => Bibliothek.tue("liste_aendere", { id: wurzel.kennung, weg: [index] }) }] : [])
                }
                }
            }
        }
        Schrift {
            visible: wurzel.art === "kuenstler"
            text: Sprache.t("Alben", "Albums")
            stufe: "ueberschrift"
            font.weight: Font.Bold
        }
        Flow {
            visible: wurzel.art === "kuenstler"
            width: parent.width
            spacing: 16
            Repeater {
                model: wurzel.d?.alben_liste ?? []
                AlbumKachel {
                    required property var modelData
                    width: wurzel.schmal ? 130 : 160
                    album: modelData
                    onOeffnen: Ansicht.oeffne("album", modelData.id)
                    onMenue: (x, y) => Ansicht.albumMenue(this, x, y, modelData)
                }
            }
        }
        Regal {
            visible: wurzel.art === "kuenstler" && alben.length > 0
            width: parent.width
            titel: Sprache.t("Singles und EPs", "Singles and EPs")
            alben: wurzel.d?.singles ?? []
            kachel: 140
        }
        Regal {
            visible: wurzel.art === "kuenstler" && alben.length > 0
            width: parent.width
            titel: Sprache.t("Ähnliche Künstler", "Similar artists")
            alben: wurzel.d?.aehnlich ?? []
            art: "kuenstler"
            kachel: 120
        }
        // Angaben zum Album: wer geschrieben und produziert hat, Label, Erscheinungstag
        Column {
            readonly property var zeilen: {
                const d = wurzel.d, g = wurzel.angaben;
                if (!d || wurzel.art !== "album" || !wurzel.netz)
                    return [];
                const z = [];
                const datum = d.datum ? new Date(d.datum + "T12:00:00") : null;
                if (datum && !isNaN(datum))
                    z.push([Sprache.t("Erschienen", "Released"), datum.toLocaleDateString(Sprache.gebiet, Sprache.t("d. MMMM yyyy", "d MMMM yyyy"))]);
                const label = (g.label ?? []).length ? g.label.join(", ") : (d.label ?? "");
                if (label)
                    z.push([Sprache.t("Label", "Label"), label]);
                if ((d.genres ?? []).length)
                    z.push([Sprache.t("Genre", "Genre"), d.genres.join(", ")]);
                for (const [k, de, en] of [["songwriter", "Songwriter", "Songwriters"], ["komponist", "Komposition", "Composers"], ["texter", "Text", "Lyrics"], ["produzent", "Produktion", "Producers"], ["mischung", "Mischung", "Mixing"], ["mastering", "Mastering", "Mastering"]])
                    if ((g[k] ?? []).length)
                        z.push([Sprache.t(de, en), g[k].join(", ")]);
                if ((d.mitwirkende ?? []).length > 1)
                    z.push([Sprache.t("Mitwirkende", "Featuring"), d.mitwirkende.join(", ")]);
                return z;
            }
            visible: zeilen.length > 0
            width: parent.width
            spacing: 10
            Schrift {
                text: Sprache.t("Angaben", "Details")
                stufe: "ueberschrift"
                font.weight: Font.Bold
            }
            Repeater {
                model: parent.zeilen
                Row {
                    required property var modelData
                    width: parent.width
                    spacing: 16
                    Schrift {
                        width: 130
                        text: parent.modelData[0]
                        leise: true
                    }
                    Schrift {
                        width: parent.width - 146
                        text: parent.modelData[1]
                        wrapMode: Text.Wrap
                        maximumLineCount: 4
                    }
                }
            }
        }
        Schrift {
            visible: wurzel.spotify && wurzel.d !== null
            width: parent.width
            text: (wurzel.art === "album" && (wurzel.d?.label ?? "") !== "" ? "℗ " + wurzel.d.label + " · " : "") + Sprache.t("Von Spotify · Herunterladen gibt es bei Spotify nicht (Kopierschutz, Nutzungsbedingungen).", "From Spotify · no downloading from Spotify (copy protection, terms of use).")
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            stufe: "klein"
            opacity: 0.7
        }
        Schrift {
            visible: wurzel.netz && (wurzel.d?.katalog ?? "") !== ""
            width: parent.width
            text: Sprache.t("Liedangaben: %1 · MusicBrainz · Ton: YouTube", "Song details: %1 · MusicBrainz · Audio: YouTube").arg(wurzel.d?.katalog ?? "")
            stufe: "klein"
            opacity: 0.7
        }
    }
}
}
