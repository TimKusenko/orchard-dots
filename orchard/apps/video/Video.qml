import QtQuick
import QtQuick.Controls
import QtQuick.Dialogs
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "zeit.js" as Zeit

// Video: Mediathek aus dem Videoordner (mit Unterordnern) und der Spieler.
// Seiten: start (Weiterschauen, Neu), alle, ordner. Argument: eine Videodatei oder eine Adresse.
// Wo man aufgehört hat, steht in ~/.local/state/orchard/video-stand.json.
Item {
    id: wurzel

    property string seite: "start"
    property string suche: ""
    property string argument: ""
    property Item pipAusgabe: null
    property bool bildImBild: false
    property bool vollbild: false
    property real linksFrei: 0
    readonly property alias spieler: spieler
    readonly property bool spielt: spieler.aktiv
    readonly property string heim: Quickshell.env("HOME")
    property var alle: []
    property var geschwister: [] // Videos neben einer von außen geöffneten Datei
    property bool geladen: false
    property bool fehlt: false
    property string wurzelOrdner: ""
    property int aenderung: 0
    property var _index: ({})
    property var gesehen: ({})
    property string ordnerOffen: "" // Unterordner auf der Seite „Ordner“
    property string sortierung: "name"
    property string meldung: ""
    signal pipUmschalten
    signal vollbildUmschalten

    readonly property string ordnerEinstellung: String(Einstellungen.wert("video.ordner", "")).trim()
    onOrdnerEinstellungChanged: lies()
    Component.onCompleted: {
        lies();
        oeffneArgument(argument);
    }

    function lies() {
        auftrag.neu = [];
        auftrag.rufe(["orchard-video", "liste", "-"], JSON.stringify({ ordner: ordnerEinstellung }));
    }
    function url(p) {
        return "file://" + p.split("/").map(encodeURIComponent).join("/");
    }
    function name(p) {
        const d = p.slice(p.lastIndexOf("/") + 1).replace(/\.[^.]*$/, "");
        return d.indexOf(" ") < 0 ? d.replace(/[._]+/g, " ").trim() : d;
    }
    function melde(t) {
        meldung = t;
        meldungWeg.restart();
    }
    // Eine Datei, ein file://-Verweis oder eine Adresse
    function oeffneArgument(a) {
        a = String(a || "").trim();
        if (a === "")
            return;
        if (/^(https?|rtsp|rtmp):\/\//i.test(a)) {
            oeffneAdresse(a);
            return;
        }
        if (a.startsWith("file://"))
            a = decodeURIComponent(a.slice(7));
        const e = alle.find(x => x.p === a) ?? { p: a, n: name(a), o: "", d: 0, v: "" };
        if (!alle.some(x => x.p === a)) {
            geschwister = [];
            nachbarn.rufe(["orchard-video", "liste", "-"], JSON.stringify({ ordner: a.slice(0, a.lastIndexOf("/")), flach: true }));
        }
        spiele(e);
    }
    function spiele(e) {
        const g = gesehen[e.p];
        const ab = g && Einstellungen.wert("video.fortsetzen", true) ? Zeit.fortsetzen(g.pos, g.dauer) : 0;
        spieler.ab = ab;
        spieler.video = { quelle: url(e.p), pfad: e.p, titel: e.n, schluessel: e.p, bild: e.v || "" };
    }
    function oeffneAdresse(a) {
        adresse.status = "laedt";
        adresse.fehler = "";
        streamRuf.rufe(["orchard-video", "stream", "-"], JSON.stringify({ url: a, hoehe: Number(Einstellungen.wert("video.streamHoehe", 720)) }));
    }
    function spieleStream(o) {
        const g = gesehen[o.seite];
        spieler.ab = g && Einstellungen.wert("video.fortsetzen", true) ? Zeit.fortsetzen(g.pos, g.dauer) : 0;
        spieler.video = { quelle: o.url, pfad: "", titel: o.titel, schluessel: o.seite, seite: o.seite };
    }
    readonly property var naechstes: {
        aenderung;
        const v = spieler.video;
        if (!v || !v.pfad)
            return null;
        return Zeit.naechstes(alle, v.pfad) ?? Zeit.naechstes(geschwister, v.pfad);
    }

    // ── Listen für die Seiten ──
    // Angefangene Videos und – nach einer fertigen Folge – die nächste aus dem Ordner
    readonly property var weiter: {
        aenderung;
        return Zeit.weiterschauen(gesehen, alle, _index, Einstellungen.wert("video.naechsteFolge", true), 20);
    }
    readonly property bool mitKarte: Einstellungen.wert("video.startKarte", true) && weiter.length > 0
    readonly property var neu: {
        aenderung;
        return alle.slice().sort((a, b) => b.z - a.z).slice(0, 20);
    }
    readonly property var adressen: {
        const l = [];
        for (const k in gesehen)
            if (gesehen[k].seite)
                l.push({ p: k, n: gesehen[k].titel, o: "", d: gesehen[k].dauer, v: "", seite: k, zeit: gesehen[k].zeit });
        l.sort((a, b) => b.zeit - a.zeit);
        return l.slice(0, 12);
    }
    readonly property var gefiltert: {
        aenderung;
        const s = suche.trim().toLowerCase();
        let l = s === "" ? alle.slice() : alle.filter(e => (e.n + " " + e.o).toLowerCase().indexOf(s) >= 0);
        if (seite === "ordner" && ordnerOffen !== "" && s === "")
            l = l.filter(e => e.o === ordnerOffen);
        if (sortierung === "datum")
            l.sort((a, b) => b.z - a.z);
        else if (sortierung === "laenge")
            l.sort((a, b) => b.d - a.d);
        return l;
    }
    readonly property var ordnerListe: {
        aenderung;
        return Zeit.ordnerMitStand(alle, gesehen, Sprache.t("Videoordner", "Videos folder"));
    }

    // ── Stand merken ──
    FileView {
        id: standDatei
        path: Einstellungen.zustandOrdner + "/video-stand.json"
        blockLoading: true
        printErrors: false
        atomicWrites: true
        onLoaded: {
            try {
                const d = JSON.parse(text());
                wurzel.gesehen = d && typeof d === "object" ? d : {};
            } catch (e) {
                wurzel.gesehen = {};
            }
        }
    }
    function merke(k, pos, dauer, titel, seite, fertig) {
        if (!k || !(dauer > 0))
            return;
        const g = Object.assign({}, gesehen);
        g[k] = { pos: Math.round(pos), dauer: Math.round(dauer), zeit: Date.now(), titel: titel, fertig: fertig || (gesehen[k]?.fertig ?? false) };
        if (seite)
            g[k].seite = seite;
        // Höchstens 400 Einträge: die ältesten fallen weg.
        const schl = Object.keys(g);
        if (schl.length > 400)
            schl.sort((a, b) => g[a].zeit - g[b].zeit).slice(0, schl.length - 400).forEach(x => delete g[x]);
        gesehen = g;
        speichern.restart();
    }
    function vergiss(k) {
        const g = Object.assign({}, gesehen);
        delete g[k];
        gesehen = g;
        speichern.restart();
    }
    Timer {
        id: speichern
        interval: 1500
        onTriggered: {
            Quickshell.execDetached(["mkdir", "-p", Einstellungen.zustandOrdner]);
            standDatei.setText(JSON.stringify(wurzel.gesehen));
        }
    }
    Timer {
        id: meldungWeg
        interval: 3500
        onTriggered: wurzel.meldung = ""
    }

    // ── Helfer ──
    Ruf {
        id: auftrag
        property var neu: []
        onZeile: o => {
            if (o.teil)
                neu = neu.concat(o.teil);
            if (o.fertig) {
                wurzel.alle = neu;
                const ix = {};
                neu.forEach((e, i) => ix[e.p] = i);
                wurzel._index = ix;
                wurzel.geladen = true;
                wurzel.fehlt = !!o.fehlt;
                wurzel.wurzelOrdner = o.ordner ?? "";
                wurzel.aenderung++;
                const fehlend = neu.filter(e => e.neu || e.v === "").map(e => e.p);
                if (fehlend.length > 0)
                    vorschauer.rufe(["orchard-video", "vorschau", "-"], JSON.stringify(fehlend));
            }
        }
        onFertig: (code, m) => {
            wurzel.geladen = true;
            if (code !== 0)
                wurzel.melde(m);
        }
    }
    // Angaben aus orchard-video vorschau sammeln und alle 400 ms auf einmal übernehmen
    // (Arrays in Eigenschaften sind Kopien: Einträge werden ersetzt, nicht verändert).
    property var _warte: []
    Ruf {
        id: vorschauer
        onZeile: o => {
            if (!o.p)
                return;
            wurzel._warte = wurzel._warte.concat([o]);
            sammler.restart();
        }
    }
    Timer {
        id: sammler
        interval: 400
        onTriggered: {
            const m = {};
            for (const o of wurzel._warte)
                m[o.p] = { d: o.d, v: o.v, b: o.b, h: o.h };
            wurzel._warte = [];
            const neu = l => l.map(e => m[e.p] ? Object.assign({}, e, m[e.p]) : e);
            wurzel.alle = neu(wurzel.alle);
            wurzel.geschwister = neu(wurzel.geschwister);
            wurzel.aenderung++;
        }
    }
    Ruf {
        id: nachbarn
        property var neu: []
        onZeile: o => {
            if (o.teil)
                neu = neu.concat(o.teil);
            if (o.fertig) {
                wurzel.geschwister = neu;
                neu = [];
                const fehlend = wurzel.geschwister.filter(e => e.v === "").map(e => e.p);
                if (fehlend.length > 0 && !vorschauer.laeuft)
                    vorschauer.rufe(["orchard-video", "vorschau", "-"], JSON.stringify(fehlend.slice(0, 40)));
            }
        }
    }
    Ruf {
        id: streamRuf
        onZeile: o => {
            if (o.url) {
                adresse.status = "";
                adresse.visible = false;
                wurzel.spieleStream(o);
            }
        }
        onFertig: (code, m) => {
            if (code !== 0) {
                adresse.status = "fehler";
                adresse.fehler = m;
                if (!adresse.visible)
                    wurzel.melde(m);
            }
        }
    }
    Standardordner {
        id: bilderOrdner
        art: "PICTURES"
    }

    // ── Mediathek ──
    Item {
        id: mediathek
        anchors.fill: parent
        visible: !spieler.aktiv

        // Ohne Videos: freundlich erklären
        Leer {
            anchors.centerIn: parent
            visible: wurzel.geladen && wurzel.alle.length === 0 && wurzel.suche === "" && (wurzel.seite !== "start" || wurzel.weiter.length === 0)
            symbol: wurzel.fehlt ? "folder_off" : "movie"
            titel: wurzel.fehlt ? Sprache.t("Kein Videoordner", "No videos folder") : Sprache.t("Noch keine Videos", "No videos yet")
            text: Sprache.t("Videos aus dem Ordner „", "Videos from the folder “") + (wurzel.wurzelOrdner.replace(wurzel.heim, "~") || "~/Videos") + Sprache.t("“ erscheinen hier – auch aus Unterordnern. Oder öffne eine Adresse aus dem Netz.", "” appear here – subfolders too. Or open an address from the web.")
            knopf: Sprache.t("Ordner wählen …", "Choose folder …")
            knopfSymbol: "folder_open"
            onGedrueckt: ordnerWahl.oeffne(wurzel.wurzelOrdner)
            Knopf {
                implicitHeight: 36
                symbol: "link"
                text: Sprache.t("Adresse öffnen …", "Open address …")
                onGedrueckt: adresse.auf()
            }
        }
        Leer {
            anchors.centerIn: parent
            visible: wurzel.suche !== "" && wurzel.gefiltert.length === 0
            symbol: "search_off"
            titel: Sprache.t("Nichts gefunden", "Nothing found")
            text: Sprache.t("Kein Video heißt so.", "No video has that name.")
        }

        // Start: Weiterschauen, Zuletzt hinzugefügt, Adressen
        Flickable {
            id: start
            anchors.fill: parent
            visible: wurzel.seite === "start" && wurzel.suche === "" && (wurzel.alle.length > 0 || wurzel.weiter.length > 0)
            contentHeight: spalte.height + 32
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            ScrollBar.vertical: ScrollBar {}
            Column {
                id: spalte
                width: parent.width
                spacing: 22
                topPadding: 4
                Loader {
                    x: Rahmen.rand
                    width: parent.width - 2 * Rahmen.rand
                    active: wurzel.mitKarte
                    visible: active
                    sourceComponent: Hauptkarte {
                        e: wurzel.weiter[0] ?? null
                    }
                }
                Reihe {
                    titel: wurzel.mitKarte ? Sprache.t("Als Nächstes", "Up next") : Sprache.t("Weiterschauen", "Continue watching")
                    eintraege: wurzel.mitKarte ? wurzel.weiter.slice(1) : wurzel.weiter
                    gross: !wurzel.mitKarte
                }
                Reihe {
                    titel: Sprache.t("Zuletzt hinzugefügt", "Recently added")
                    eintraege: wurzel.neu
                }
                Reihe {
                    titel: Sprache.t("Adressen aus dem Netz", "Addresses from the web")
                    eintraege: wurzel.adressen
                }
            }
        }
        Raster {
            anchors.fill: parent
            visible: wurzel.suche !== "" ? wurzel.gefiltert.length > 0 : (wurzel.seite === "alle" || (wurzel.seite === "ordner" && wurzel.ordnerOffen !== "")) && wurzel.alle.length > 0
            titel: wurzel.suche !== "" ? Sprache.t("Suche", "Search") : wurzel.seite === "ordner" ? wurzel.ordnerOffen : Sprache.t("Alle Videos", "All videos")
            zusatz: wurzel.gefiltert.length.toLocaleString(Sprache.gebiet, "f", 0)
            eintraege: wurzel.gefiltert
            aenderung: wurzel.aenderung
            gesehen: wurzel.gesehen
            onOeffnen: e => wurzel.spiele(e)
            onMenue: (e, von, x, y) => wurzel.zeigeMenue(e, von, x, y)
            kopfLinks: [
                Knopf {
                    visible: wurzel.seite === "ordner" && wurzel.suche === ""
                    width: 34
                    flach: true
                    symbol: "arrow_back"
                    Accessible.name: Sprache.t("Alle Ordner", "All folders")
                    onGedrueckt: wurzel.ordnerOffen = ""
                }
            ]
            Repeater {
                model: [["name", Sprache.t("Name", "Name")], ["datum", Sprache.t("Neu", "New")], ["laenge", Sprache.t("Länge", "Length")]]
                Knopf {
                    required property var modelData
                    height: 30
                    flach: wurzel.sortierung !== modelData[0]
                    aktiv: wurzel.sortierung === modelData[0]
                    text: modelData[1]
                    onGedrueckt: wurzel.sortierung = modelData[0]
                }
            }
        }
        Raster {
            anchors.fill: parent
            visible: wurzel.seite === "ordner" && wurzel.ordnerOffen === "" && wurzel.suche === "" && wurzel.alle.length > 0
            ordner: true
            titel: Sprache.t("Ordner", "Folders")
            zusatz: wurzel.ordnerListe.length.toLocaleString(Sprache.gebiet, "f", 0)
            eintraege: wurzel.ordnerListe
            aenderung: wurzel.aenderung
            onOeffnen: e => wurzel.ordnerOffen = e.ordner
        }
    }

    Spieler {
        id: spieler
        anchors.fill: parent
        naechstes: wurzel.naechstes
        bildImBild: wurzel.bildImBild
        pipAusgabe: wurzel.pipAusgabe
        vollbild: wurzel.vollbild
        linksFrei: wurzel.linksFrei
        onMerke: (k, pos, dauer, titel, seite, fertig) => wurzel.merke(k, pos, dauer, titel, seite, fertig)
        onZurueck: {
            video = null;
            if (wurzel.bildImBild)
                wurzel.pipUmschalten();
            if (wurzel.vollbild)
                wurzel.vollbildUmschalten();
            mediathek.forceActiveFocus();
        }
        onSpieleNaechstes: if (wurzel.naechstes)
            wurzel.spiele(wurzel.naechstes)
        onPipUmschalten: wurzel.pipUmschalten()
        onVollbildUmschalten: wurzel.vollbildUmschalten()
        onStandbild: r => {
            const t = new Date();
            const z = Qt.formatDateTime(t, "yyyy-MM-dd HH.mm.ss");
            const ziel = (bilderOrdner.pfad || wurzel.heim) + "/" + Sprache.t("Standbild ", "Still ") + z + ".png";
            if (r.saveToFile(ziel))
                wurzel.melde(Sprache.t("Gesichert in Bilder", "Saved to Pictures"));
        }
    }

    // ── Rechtsklick auf ein Video ──
    function zeigeMenue(e, von, x, y) {
        const g = gesehen[e.p];
        menue.zeige(von, x, y, [
            { symbol: "play_arrow", text: g && Zeit.fortsetzen(g.pos, g.dauer) > 0 ? Sprache.t("Weiterschauen", "Resume") : Sprache.t("Abspielen", "Play"), tun: () => wurzel.spiele(e) },
            { symbol: "replay", text: Sprache.t("Von vorn abspielen", "Play from start"), aus: !(g && g.pos > 0), tun: () => {
                    wurzel.vergiss(e.p);
                    wurzel.spiele(e);
                } },
            { symbol: g && g.fertig ? "visibility_off" : "visibility", text: g && g.fertig ? Sprache.t("Als nicht gesehen markieren", "Mark as unwatched") : Sprache.t("Als gesehen markieren", "Mark as watched"), tun: () => {
                    if (g && g.fertig)
                        wurzel.vergiss(e.p);
                    else
                        wurzel.merke(e.p, e.d || 1, e.d || 1, e.n, "", true);
                } },
            null,
            { symbol: "open_in_new", text: Sprache.t("In mpv öffnen", "Open in mpv"), tun: () => Quickshell.execDetached(["mpv", "--force-window=yes", "--", e.seite || e.p]) },
            { symbol: "folder_open", text: Sprache.t("In Dateien zeigen", "Show in Files"), aus: !!e.seite, tun: () => Quickshell.execDetached(["orchard-app", "dateien", e.p]) },
            { symbol: "close", text: Sprache.t("Aus „Weiterschauen“ entfernen", "Remove from “Continue”"), aus: !(g && Zeit.fortsetzen(g.pos, g.dauer) > 0), tun: () => wurzel.vergiss(e.p) }
        ]);
    }
    Menue {
        id: menue
    }

    // Eine Reihe auf der Startseite
    component Reihe: Column {
        id: reihe
        property string titel: ""
        property var eintraege: []
        property bool gross: false
        visible: eintraege.length > 0
        width: parent ? parent.width : 0
        spacing: 10
        Schrift {
            x: Rahmen.rand
            text: reihe.titel
            stufe: "ueberschrift"
            font.weight: Font.Bold
        }
        ListView {
            id: band
            width: parent.width
            height: Math.round((reihe.gross ? 300 : 236) * 9 / 16) + 56
            orientation: ListView.Horizontal
            spacing: 18
            leftMargin: Rahmen.rand
            rightMargin: Rahmen.rand
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: reihe.eintraege.length
            ScrollBar.horizontal: ScrollBar {
                policy: band.contentWidth > band.width ? ScrollBar.AsNeeded : ScrollBar.AlwaysOff
            }
            delegate: Kachel {
                id: k
                required property int index
                readonly property var e: (wurzel.aenderung, reihe.eintraege[index] ?? null)
                readonly property var g: e ? wurzel.gesehen[e.p] ?? null : null
                width: reihe.gross ? 300 : 236
                titel: e?.n ?? ""
                bild: e?.v ?? ""
                dauer: e?.d ?? 0
                symbol: e?.seite ? "public" : "movie"
                anteil: g && Zeit.fortsetzen(g.pos, g.dauer) > 0 ? Zeit.anteil(g.pos, g.dauer) : 0
                fertig: Zeit.gesehen(g)
                zeile: {
                    if (!e)
                        return "";
                    if (e.naechste)
                        return [Sprache.t("Nächste Folge", "Next episode"), e.o].filter(x => x !== "").join(" · ");
                    if (anteil > 0)
                        return Sprache.t("Noch ", "") + Zeit.lang(g.dauer - g.pos, Sprache.deutsch) + Sprache.t("", " left");
                    if (e.seite)
                        return e.seite.replace(/^https?:\/\/(www\.)?/, "").replace(/\/.*$/, "");
                    return [e.o, e.d > 0 ? Zeit.lang(e.d, Sprache.deutsch) : ""].filter(x => x !== "").join(" · ");
                }
                onOeffnen: e.seite ? wurzel.oeffneAdresse(e.seite) : wurzel.spiele(e)
                onMenue: (x, y) => wurzel.zeigeMenue(e, k, x, y)
            }
        }
    }

    // Große Karte oben auf der Startseite: das zuletzt geschaute Video (oder die nächste Folge)
    component Hauptkarte: Rectangle {
        id: karte
        property var e: null
        readonly property var g: e ? wurzel.gesehen[e.p] ?? null : null
        readonly property real rest: g ? Zeit.fortsetzen(g.pos, g.dauer) : 0
        function los() {
            if (!e)
                return;
            if (e.seite)
                wurzel.oeffneAdresse(e.seite);
            else
                wurzel.spiele(e);
        }
        height: Math.min(250, Math.max(170, Math.round(width * 0.24)))
        radius: Math.max(12, Math.min(Optik.kartenRundung, 22))
        color: Rahmen.karte
        border.width: 1
        border.color: Optik.linie
        Kachel {
            id: bildKachel
            x: 14
            y: 14
            width: Math.round((karte.height - 28) * 16 / 9)
            height: karte.height - 28
            titel: ""
            bild: karte.e?.v ?? ""
            dauer: karte.e?.d ?? 0
            symbol: karte.e?.seite ? "public" : "movie"
            anteil: karte.rest > 0 ? Zeit.anteil(karte.g.pos, karte.g.dauer) : 0
            onOeffnen: karte.los()
        }
        Column {
            anchors.left: bildKachel.right
            anchors.leftMargin: 22
            anchors.right: parent.right
            anchors.rightMargin: 22
            anchors.verticalCenter: parent.verticalCenter
            spacing: 6
            Schrift {
                stufe: "abschnitt"
                color: Optik.akzent
                text: karte.e?.naechste ? Sprache.t("Nächste Folge", "Next episode") : Sprache.t("Weiterschauen", "Continue watching")
            }
            Schrift {
                width: parent.width
                stufe: "titel"
                text: karte.e?.n ?? ""
            }
            Schrift {
                width: parent.width
                stufe: "klein"
                text: {
                    const e = karte.e;
                    if (!e)
                        return "";
                    const teile = [];
                    if (karte.rest > 0)
                        teile.push(Sprache.t("Noch ", "") + Zeit.lang(karte.g.dauer - karte.g.pos, Sprache.deutsch) + Sprache.t("", " left"));
                    else if (e.d > 0)
                        teile.push(Zeit.lang(e.d, Sprache.deutsch));
                    if (e.o)
                        teile.push(e.o);
                    if (e.seite)
                        teile.push(e.seite.replace(/^https?:\/\/(www\.)?/, "").replace(/\/.*$/, ""));
                    return teile.join(" · ");
                }
            }
            Item {
                width: 1
                height: 8
            }
            Row {
                spacing: 8
                Knopf {
                    aktiv: true
                    symbol: "play_arrow"
                    text: karte.rest > 0 ? Sprache.t("Weiter bei ", "Resume at ") + Zeit.dauer(karte.g.pos) : Sprache.t("Abspielen", "Play")
                    onGedrueckt: karte.los()
                }
                Knopf {
                    visible: karte.rest > 0 && !karte.e?.seite
                    symbol: "replay"
                    text: Sprache.t("Von vorn", "Start over")
                    onGedrueckt: {
                        wurzel.vergiss(karte.e.p);
                        wurzel.spiele(karte.e);
                    }
                }
            }
        }
    }

    // ── Adresse öffnen ──
    FocusScope {
        id: adresse
        property string status: "" // "" | laedt | fehler
        property string fehler: ""
        function auf() {
            visible = true;
            feld.text = "";
            status = "";
            feld.feld.forceActiveFocus();
        }
        anchors.fill: parent
        visible: false
        z: 80
        Rectangle {
            anchors.fill: parent
            color: Qt.rgba(0, 0, 0, 0.35)
            MouseArea {
                anchors.fill: parent
                onClicked: adresse.visible = false
            }
        }
        Rectangle {
            anchors.centerIn: parent
            width: Math.min(520, parent.width - 48)
            height: inhalt.height + 44
            radius: Math.min(22, Optik.rundung)
            color: Rahmen.karte
            border.width: 1
            border.color: Optik.linie
            MouseArea {
                anchors.fill: parent
            }
            Column {
                id: inhalt
                x: 22
                y: 22
                width: parent.width - 44
                spacing: 12
                Schrift {
                    text: Sprache.t("Adresse öffnen", "Open address")
                    stufe: "ueberschrift"
                }
                Schrift {
                    width: parent.width
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    leise: true
                    text: Sprache.t("Eine Videodatei im Netz, ein Stream (m3u8) oder eine Videoseite – Seiten löst yt-dlp auf.", "A video file on the web, a stream (m3u8) or a video page – pages are resolved by yt-dlp.")
                }
                Suchfeld {
                    id: feld
                    width: parent.width
                    height: 36
                    symbol: "link"
                    hinweis: "https://…"
                    onAngenommen: if (text.trim() !== "")
                        wurzel.oeffneAdresse(text.trim())
                    feld.Keys.onEscapePressed: adresse.visible = false
                }
                Schrift {
                    visible: adresse.status !== ""
                    width: parent.width
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    color: adresse.status === "fehler" ? Optik.warnung : Optik.leise
                    text: adresse.status === "laedt" ? Sprache.t("Wird geöffnet …", "Opening …") : adresse.fehler
                }
                Row {
                    anchors.right: parent.right
                    spacing: 8
                    Knopf {
                        text: Sprache.t("Abbrechen", "Cancel")
                        onGedrueckt: {
                            streamRuf.abbrechen();
                            adresse.visible = false;
                        }
                    }
                    Knopf {
                        aktiv: true
                        symbol: "play_arrow"
                        text: Sprache.t("Abspielen", "Play")
                        enabled: feld.text.trim() !== "" && adresse.status !== "laedt"
                        onGedrueckt: wurzel.oeffneAdresse(feld.text.trim())
                    }
                }
            }
        }
    }

    FileDialog {
        id: dateiWahl
        title: Sprache.t("Video öffnen", "Open video")
        nameFilters: [Sprache.t("Videos", "Videos") + " (*.mp4 *.m4v *.mkv *.webm *.mov *.avi *.wmv *.flv *.mpg *.mpeg *.ts *.ogv *.3gp)", Sprache.t("Alle Dateien", "All files") + " (*)"]
        onAccepted: wurzel.oeffneArgument(String(selectedFile))
    }
    function oeffneAdresseDialog() {
        adresse.auf();
    }
    function dateiOeffnen() {
        dateiWahl.open();
    }
    Ordnerbrowser {
        id: ordnerWahl
        titel: Sprache.t("Videoordner wählen", "Choose videos folder")
        onGewaehlt: p => Einstellungen.setze("video.ordner", p.startsWith(wurzel.heim + "/") ? "~" + p.slice(wurzel.heim.length) : p)
    }
    function ordnerWaehlen() {
        ordnerWahl.oeffne(wurzelOrdner);
    }

    // Hineinziehen: Videos spielen, Untertitel-Dateien zum laufenden Video
    DropArea {
        anchors.fill: parent
        keys: ["text/uri-list"]
        onDropped: d => {
            const u = (d.urls ?? [])[0];
            if (!u)
                return;
            const s = String(u);
            const p = s.startsWith("file://") ? decodeURIComponent(s.slice(7)) : s;
            if (/\.(srt|vtt|ass|ssa)$/i.test(p) && spieler.aktiv)
                spieler.untertitelDatei(p);
            else
                wurzel.oeffneArgument(p);
        }
    }

    // Kurze Meldung unten
    Rectangle {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 24
        z: 85
        visible: wurzel.meldung !== ""
        width: Math.min(parent.width - 48, mText.implicitWidth + 32)
        height: 38
        radius: 19
        color: Rahmen.karte
        border.width: 1
        border.color: Optik.linie
        Schrift {
            id: mText
            anchors.centerIn: parent
            width: parent.width - 32
            horizontalAlignment: Text.AlignHCenter
            text: wurzel.meldung
        }
    }
}
