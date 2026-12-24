import QtQuick
import QtQuick.Controls
import qs.dienste
import qs.bausteine
import qs.module.musik

// Freie Musik herunterladen – nur aus legalen Quellen mit freier Lizenz: Internet Archive (Creative Commons
// oder gemeinfrei) und Jamendo (mit eigener Client-ID). Die Dateien landen im Musikordner, daneben eine
// LIZENZ.txt. Kein Laden von Streamingdiensten oder Videoseiten.
Item {
    id: wurzel

    property string quelle: "ia" // ia | jamendo
    property var treffer: []
    property var eintrag: null // Internet Archive: gewählter Eintrag mit Dateien
    property string fehler: ""
    property bool gesucht: false
    property var fortschritt: null
    readonly property string jamendo: Einstellungen.wert("musik.jamendoKennung", "")

    function suche() {
        const q = feld.text.trim();
        if (q === "")
            return;
        fehler = "";
        eintrag = null;
        treffer = [];
        if (quelle === "ia")
            ruf.rufe(["orchard-musik-netz", "ia-suche", "-"], JSON.stringify({ q: q }));
        else
            ruf.rufe(["orchard-musik-netz", "jamendo-suche", "-"], JSON.stringify({ q: q, kennung: jamendo }));
    }
    function oeffne(t) {
        fehler = "";
        ruf.rufe(["orchard-musik-netz", "ia-dateien", "-"], JSON.stringify({ kennung: t.kennung }));
    }
    function lade(befehl, args) {
        fehler = "";
        fortschritt = { name: "", n: 0, gesamt: 0 };
        laden.rufe(["orchard-musik-netz", befehl, "-"], JSON.stringify(args));
    }

    Ruf {
        id: ruf
        onZeile: o => {
            if (o.treffer !== undefined) {
                wurzel.treffer = o.treffer;
                wurzel.gesucht = true;
            } else if (o.eintrag !== undefined)
                wurzel.eintrag = o.eintrag;
        }
        onFertig: (code, meldung) => {
            if (code !== 0)
                wurzel.fehler = meldung;
        }
    }
    Ruf {
        id: laden
        reihe: true
        onZeile: o => {
            if (o.fortschritt !== undefined)
                wurzel.fortschritt = o.fortschritt;
            else if (o.ergebnis !== undefined) {
                Bibliothek.melde(o.ergebnis.neu > 0 ? Sprache.t("%1 Titel heruntergeladen.", "%1 songs downloaded.").arg(o.ergebnis.neu) : Sprache.t("Ist schon im Musikordner.", "Already in the music folder."), true);
                for (const q of Bibliothek.quellen)
                    if (q.art === "ordner")
                        Bibliothek.tue("abgleich", { id: q.id });
            }
        }
        onFertig: (code, meldung) => {
            wurzel.fortschritt = null;
            if (code !== 0)
                wurzel.fehler = meldung;
        }
    }

    Kopf {
        id: kopf
        x: 24
        width: parent.width - 48
        titel: Sprache.t("Freie Musik", "Free music")
    }
    Column {
        id: oben
        anchors.top: kopf.bottom
        anchors.topMargin: 10
        x: 24
        width: parent.width - 48
        spacing: 12
        Schrift {
            width: parent.width
            text: Sprache.t("Nur frei lizenzierte Musik (Creative Commons oder gemeinfrei). Sie landet in deinem Musikordner, mit einer LIZENZ.txt daneben. Eigene, gekaufte Dateien legst du einfach in den Musikordner.", "Only freely licensed music (Creative Commons or public domain). It goes into your music folder with a LICENSE file next to it. Music you bought: just put the files in your music folder.")
            leise: true
            wrapMode: Text.Wrap
        }
        Row {
            spacing: 12
            Umschalter {
                anchors.verticalCenter: parent.verticalCenter
                wahlen: [{ id: "ia", text: "Internet Archive", symbol: "account_balance" }, { id: "jamendo", text: "Jamendo", symbol: "music_note" }]
                wahl: wurzel.quelle
                onGewaehlt: id => {
                    wurzel.quelle = id;
                    wurzel.treffer = [];
                    wurzel.eintrag = null;
                    wurzel.gesucht = false;
                    wurzel.fehler = "";
                }
            }
            Suchfeld {
                id: feld
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(360, oben.width - 330)
                hinweis: Sprache.t("Künstler, Album, Stil …", "Artist, album, genre …")
                onAngenommen: wurzel.suche()
            }
            Knopf {
                anchors.verticalCenter: parent.verticalCenter
                height: 36
                aktiv: true
                symbol: "search"
                text: Sprache.t("Suchen", "Search")
                enabled: feld.text.trim() !== "" && !ruf.laeuft && (wurzel.quelle === "ia" || wurzel.jamendo !== "")
                onGedrueckt: wurzel.suche()
            }
        }
        Schrift {
            width: parent.width
            visible: wurzel.quelle === "jamendo" && wurzel.jamendo === ""
            text: Sprache.t("Für Jamendo braucht es eine eigene, kostenlose Client-ID von Jamendo. Trag sie in den Einstellungen unter Musik ein.", "Jamendo needs your own free client ID from Jamendo. Enter it in Settings under Music.")
            color: Optik.warnung
            wrapMode: Text.Wrap
        }
        Schrift {
            width: parent.width
            visible: wurzel.fehler !== ""
            text: wurzel.fehler
            color: Optik.warnung
            wrapMode: Text.Wrap
        }
        Schrift {
            visible: ruf.laeuft
            text: Sprache.t("Sucht …", "Searching …")
            leise: true
        }
        Schrift {
            visible: wurzel.fortschritt !== null
            width: parent.width
            text: Sprache.t("Lädt %1 (%2 von %3) …", "Downloading %1 (%2 of %3) …").arg(wurzel.fortschritt?.name ?? "").arg((wurzel.fortschritt?.n ?? 0) + 1).arg(wurzel.fortschritt?.gesamt ?? 0)
            color: Optik.akzent
        }
        // Internet Archive: gewählter Eintrag
        Item {
            visible: wurzel.eintrag !== null
            width: parent.width
            height: 40
            Knopf {
                id: zurueckKnopf
                anchors.verticalCenter: parent.verticalCenter
                height: 34
                flach: true
                symbol: "arrow_back"
                text: Sprache.t("Treffer", "Results")
                onGedrueckt: wurzel.eintrag = null
            }
            Schrift {
                anchors.left: zurueckKnopf.right
                anchors.leftMargin: 10
                anchors.right: alleKnopf.left
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                text: (wurzel.eintrag?.titel ?? "") + ((wurzel.eintrag?.kuenstler ?? "") !== "" ? "  ·  " + wurzel.eintrag.kuenstler : "")
                font.weight: Font.DemiBold
            }
            Knopf {
                id: alleKnopf
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: 34
                aktiv: true
                symbol: "download"
                text: Sprache.t("Alle herunterladen", "Download all")
                enabled: !laden.laeuft && (wurzel.eintrag?.dateien ?? []).length > 0
                onGedrueckt: wurzel.lade("ia-laden", { kennung: wurzel.eintrag.kennung })
            }
        }
    }
    ListView {
        id: liste
        anchors {
            top: oben.bottom
            left: parent.left
            right: parent.right
            bottom: parent.bottom
            topMargin: 12
            leftMargin: 16
            rightMargin: 16
        }
        clip: true
        spacing: 2
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
        model: wurzel.eintrag !== null ? wurzel.eintrag.dateien : wurzel.treffer
        delegate: Rectangle {
            id: zeile
            required property var modelData
            required property int index
            readonly property bool datei: wurzel.eintrag !== null
            width: liste.width
            height: 52
            radius: Math.min(12, Optik.rundung)
            color: zeilenMaus.containsMouse ? Optik.beruehrt : "transparent"
            Symbol {
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                name: zeile.datei || wurzel.quelle === "jamendo" ? "music_note" : "album"
                color: Optik.leise
            }
            Column {
                x: 44
                width: parent.width - x - knopf.width - 24
                anchors.verticalCenter: parent.verticalCenter
                spacing: 1
                Schrift {
                    width: parent.width
                    text: zeile.modelData.titel
                    font.weight: Font.Medium
                }
                Schrift {
                    width: parent.width
                    text: zeile.datei ? [zeile.modelData.nr, zeile.modelData.dauer > 0 ? Bibliothek.zeit(zeile.modelData.dauer) : "", zeile.modelData.groesse > 0 ? Bibliothek.groesse(zeile.modelData.groesse) : ""].filter(x => x && x !== "").join("  ·  ") : [zeile.modelData.kuenstler, zeile.modelData.album, zeile.modelData.jahr, zeile.modelData.lizenz.replace(/^https?:\/\/(www\.)?/, "")].filter(x => x && x !== "").join("  ·  ")
                    leise: true
                    groesse: Optik.klein
                }
            }
            MouseArea {
                id: zeilenMaus
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: !zeile.datei && wurzel.quelle === "ia" ? Qt.PointingHandCursor : Qt.ArrowCursor
                onClicked: if (!zeile.datei && wurzel.quelle === "ia")
                    wurzel.oeffne(zeile.modelData)
            }
            Knopf {
                id: knopf
                anchors.right: parent.right
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                height: 32
                flach: true
                symbol: zeile.datei || wurzel.quelle === "jamendo" ? "download" : "chevron_right"
                text: zeile.datei || wurzel.quelle === "jamendo" ? Sprache.t("Laden", "Download") : Sprache.t("Titel", "Tracks")
                enabled: !laden.laeuft
                onGedrueckt: {
                    if (zeile.datei)
                        wurzel.lade("ia-laden", { kennung: wurzel.eintrag.kennung, dateien: [zeile.modelData.name] });
                    else if (wurzel.quelle === "jamendo")
                        wurzel.lade("jamendo-laden", { kennung: wurzel.jamendo, titel: [zeile.modelData] });
                    else
                        wurzel.oeffne(zeile.modelData);
                }
            }
        }
    }
    Leer {
        anchors.centerIn: liste
        visible: wurzel.gesucht && wurzel.treffer.length === 0 && wurzel.eintrag === null && !ruf.laeuft && wurzel.fehler === ""
        symbol: "public"
        titel: Sprache.t("Nichts Freies gefunden", "No free music found")
        text: Sprache.t("Versuch es mit einem anderen Begriff.", "Try a different term.")
    }
}
