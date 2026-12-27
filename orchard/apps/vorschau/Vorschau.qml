import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "../dateien" as D
import "werkzeug.js" as Werkzeug

// Vorschau: PDFs und Bilder. PDF: Seiten untereinander, Miniaturen links, Suche im Text, Text auswählen und
// kopieren, hervorheben, Notizen, Text, Formen, Zeichnen, Unterschrift, Formulare ausfüllen, Seiten drehen,
// löschen, umordnen und aus anderen PDFs einfügen. Bilder: siehe Bildbearbeitung.
// Nichts ändert die Datei, bis gesichert wird – dann als neue Datei oder (nach Rückfrage) über das Original.
FocusScope {
    id: wurzel

    property string pfad: ""
    readonly property string art: /\.pdf$/i.test(pfad) ? "pdf" : pfad !== "" ? "bild" : ""
    readonly property string name: pfad.replace(/^.*\//, "")
    readonly property string heim: Quickshell.env("HOME") || ""
    property bool laedt: false
    property string fehler: ""
    // PDF
    property var seiten: [] // [{ q, s, drehen, b, h }] – b, h in pt, wie die Datei die Seite zeigt
    property var anmerkungen: ({}) // "q|s" → [Anmerkung]
    property var werte: ({}) // Formularwerte
    property var felder: []
    property var bilder: ({}) // "q|s|breite" → Bilddatei
    property var woerter: ({}) // "q|s" → Wörter
    property int stand: 0
    property var _verlauf: []
    property bool geaendert: false
    signal sichernAbgebrochen // Sichern-Blatt abgebrochen oder Sichern fehlgeschlagen (Schließen wartet dann nicht mehr)
    property real zoom: 1
    readonly property real _breiteste: seiten.reduce((m, s) => Math.max(m, s.drehen % 180 ? s.h : s.b), 1)
    readonly property real _hoechste: seiten.reduce((m, s) => Math.max(m, s.drehen % 180 ? s.b : s.h), 1)
    readonly property real massstab: Math.max(0.1, (Einstellungen.wert("vorschau.anpassen", "breite") === "seite" ? Math.min((liste.width - 48) / _breiteste, (liste.height - 30) / _hoechste) : Math.min((liste.width - 48) / _breiteste, 1.6)) * zoom)
    property int aktuelleSeite: 0
    property bool zeigeAktuelle: false
    property bool markieren: false
    property string werkzeug: "auswahl"
    property color farbe: Einstellungen.wert("vorschau.stiftFarbe", "#e5484d")
    property color markierFarbe: Einstellungen.wert("vorschau.markierFarbe", "#ffd84a")
    property real breite: 2
    property var unterschrift: null
    property var gewaehlt: ({ k: "", i: -1 })
    property string auswahlText: ""
    property string meldung: ""
    // Suche
    property string suchText: ""
    property var treffer: []
    property int trefferStelle: -1
    readonly property bool seitenleiste: Einstellungen.wert("vorschau.seitenleiste", true) === true && art === "pdf" && seiten.length > 1
    readonly property var bildTeil: bildLader.item
    signal auswahlWeg
    signal zuFokus

    // --- Öffnen ---------------------------------------------------------------------------------------
    function oeffne(p) {
        p = String(p || "").replace(/^file:\/\//, "");
        try {
            p = decodeURIComponent(p);
        } catch (e) {}
        if (p.startsWith("~/"))
            p = heim + p.slice(1);
        if (p === "")
            return;
        if (geaendert && p !== pfad) {
            frage.frage(Sprache.t("Änderungen verwerfen?", "Discard changes?"), Sprache.t("„%1“ hat Änderungen, die noch nicht gesichert sind.", "“%1” has changes that have not been saved.").arg(name), Sprache.t("Verwerfen", "Discard"), true, () => {
                geaendert = false;
                oeffne(p);
            });
            return;
        }
        pfad = p;
        fehler = "";
        seiten = [];
        anmerkungen = {};
        werte = {};
        felder = [];
        woerter = {};
        treffer = [];
        trefferStelle = -1;
        _verlauf = [];
        geaendert = false;
        zoom = 1;
        aktuelleSeite = 0;
        gewaehlt = { k: "", i: -1 };
        merkeZuletzt(p);
        if (art === "pdf") {
            laedt = true;
            infoRuf.rufe(["orchard-vorschau", "info", "-"], JSON.stringify({ pfad: p }));
        }
    }
    Ruf {
        id: infoRuf
        onZeile: o => {
            if (!o.seiten)
                return;
            wurzel.seiten = o.seiten.map((m, i) => ({ q: wurzel.pfad, s: i, drehen: 0, b: m[0], h: m[1] }));
            wurzel.laedt = false;
            if (o.formular)
                feldRuf.rufe(["orchard-vorschau", "felder", "-"], JSON.stringify({ pfad: wurzel.pfad }));
            liste.forceActiveFocus();
        }
        onFertig: (code, m) => {
            wurzel.laedt = false;
            if (code !== 0)
                wurzel.fehler = m;
        }
    }
    Ruf {
        id: feldRuf
        onZeile: o => {
            if (o.felder)
                wurzel.felder = o.felder;
        }
    }

    // Zuletzt geöffnet (nur auf diesem Gerät)
    property var zuletzt: []
    FileView {
        id: zuletztDatei
        path: Einstellungen.zustandOrdner + "/vorschau-zuletzt.json"
        printErrors: false
        atomicWrites: true
        onLoaded: {
            try {
                const l = JSON.parse(text());
                wurzel.zuletzt = Array.isArray(l) ? l.filter(x => typeof x === "string") : [];
            } catch (e) {}
        }
    }
    function merkeZuletzt(p) {
        zuletzt = [p].concat(zuletzt.filter(x => x !== p)).slice(0, 12);
        zuletztDatei.setText(JSON.stringify(zuletzt));
    }

    // --- Seitenbilder: ein Arbeiter, solange das Fenster offen ist ----------------------------------
    property var _gebeten: ({})
    property string _bitten: ""
    function bitte(q, s, b) {
        const k = q + "|" + s + "|" + b;
        if (_gebeten[k])
            return;
        _gebeten[k] = true;
        const z = JSON.stringify({ pfad: q, seite: s + 1, breite: b }) + "\n";
        if (arbeiter.processId)
            arbeiter.write(z);
        else {
            _bitten += z;
            arbeiter.running = true;
        }
    }
    Process {
        id: arbeiter
        command: ["orchard-vorschau", "arbeiter", "-"]
        stdinEnabled: true
        onStarted: {
            write(wurzel._bitten);
            wurzel._bitten = "";
        }
        onExited: wurzel._gebeten = {}
        stdout: SplitParser {
            onRead: z => {
                try {
                    const o = JSON.parse(z);
                    if (o.bild)
                        wurzel.bilder[o.pfad + "|" + (o.seite - 1) + "|" + o.breite] = o.bild;
                    neuZeichnen.restart();
                } catch (e) {}
            }
        }
    }
    Timer {
        id: neuZeichnen
        interval: 60
        onTriggered: wurzel.stand++
    }
    function brauchtWoerter(q, s) {
        const k = q + "|" + s;
        if (woerter[k] !== undefined)
            return;
        woerter[k] = [];
        wortRuf.rufe(["orchard-vorschau", "woerter", "-"], JSON.stringify({ pfad: q, seite: s + 1 }));
    }
    Ruf {
        id: wortRuf
        reihe: true
        onZeile: o => {
            if (o.woerter) {
                wurzel.woerter[o.pfad + "|" + (o.seite - 1)] = o.woerter;
                wurzel.stand++;
            }
        }
    }

    // --- Ändern (mit Widerrufen) ----------------------------------------------------------------------
    function _merke() {
        _verlauf = _verlauf.concat([JSON.stringify({ s: seiten, a: anmerkungen, w: werte })]).slice(-80);
        geaendert = true;
    }
    function zurueck() {
        if (_verlauf.length === 0)
            return;
        const z = JSON.parse(_verlauf[_verlauf.length - 1]);
        _verlauf = _verlauf.slice(0, -1);
        seiten = z.s;
        anmerkungen = z.a;
        werte = z.w;
        gewaehlt = { k: "", i: -1 };
        geaendert = _verlauf.length > 0;
        stand++;
    }
    function _setzeListe(k, l) {
        const n = Object.assign({}, anmerkungen);
        n[k] = l;
        anmerkungen = n;
        stand++;
    }
    function neu(k, an) {
        _merke();
        _setzeListe(k, (anmerkungen[k] ?? []).concat([an]));
        gewaehlt = { k: k, i: anmerkungen[k].length - 1 };
    }
    property bool _zieht: false
    function aendere(k, i, an) {
        if (!_zieht)
            _merke();
        _zieht = true;
        ziehPause.restart();
        const l = (anmerkungen[k] ?? []).slice();
        l[i] = an;
        _setzeListe(k, l);
    }
    Timer {
        id: ziehPause
        interval: 400
        onTriggered: wurzel._zieht = false
    }
    function entferne(k, i) {
        const l = (anmerkungen[k] ?? []).slice();
        if (i < 0 || i >= l.length)
            return;
        _merke();
        l.splice(i, 1);
        _setzeListe(k, l);
        gewaehlt = { k: "", i: -1 };
    }
    function setzeFeld(name, wert) {
        if (!_zieht)
            _merke();
        _zieht = true;
        ziehPause.restart();
        const w = Object.assign({}, werte);
        w[name] = wert;
        werte = w;
        stand++;
    }
    function dreheSeite(i, um) {
        _merke();
        const l = seiten.slice();
        l[i] = Object.assign({}, l[i], { drehen: ((l[i].drehen + um) % 360 + 360) % 360 });
        seiten = l;
    }
    function loescheSeite(i) {
        if (seiten.length <= 1) {
            melde(Sprache.t("Die letzte Seite bleibt.", "The last page stays."));
            return;
        }
        _merke();
        const l = seiten.slice();
        l.splice(i, 1);
        seiten = l;
        aktuelleSeite = Math.min(aktuelleSeite, l.length - 1);
    }
    function verschiebeSeite(von, nach) {
        if (von === nach || von < 0)
            return;
        _merke();
        const l = seiten.slice(), s = l.splice(von, 1)[0];
        l.splice(nach, 0, s);
        seiten = l;
        aktuelleSeite = nach;
    }
    // Seiten einer anderen PDF einfügen
    property int _einfuegenBei: 0
    property string _einfuegenPfad: ""
    function einfuegen(p, bei) {
        _einfuegenBei = bei;
        _einfuegenPfad = p;
        einfuegRuf.rufe(["orchard-vorschau", "info", "-"], JSON.stringify({ pfad: p }));
    }
    Ruf {
        id: einfuegRuf
        onZeile: o => {
            if (!o.seiten)
                return;
            wurzel._merke();
            const neu = o.seiten.map((m, i) => ({ q: wurzel._einfuegenPfad, s: i, drehen: 0, b: m[0], h: m[1] }));
            const l = wurzel.seiten.slice();
            l.splice(wurzel._einfuegenBei, 0, ...neu);
            wurzel.seiten = l;
            wurzel.melde(Sprache.t("%1 Seiten eingefügt", "%1 pages inserted").arg(neu.length));
        }
        onFertig: (code, m) => {
            if (code !== 0)
                wurzel.melde(m);
        }
    }

    // --- Sichern --------------------------------------------------------------------------------------
    function sichern(als) {
        if (art === "bild") {
            bildTeil?.frageSichern(als);
            return;
        }
        if (art !== "pdf" || seiten.length === 0)
            return;
        const wahl = als === "kopie" ? "kopie" : als === "ersetzen" ? "ueberschreiben" : Einstellungen.wert("vorschau.sichern", "frage");
        if (wahl === "frage")
            sichernBlatt.auf();
        else
            _sichere(wahl === "ueberschreiben");
    }
    function _sichere(ueberschreiben) {
        const an = [];
        for (const k of Object.keys(anmerkungen)) {
            const t = k.lastIndexOf("|"), q = k.slice(0, t), s = +k.slice(t + 1);
            for (const a of anmerkungen[k])
                if (a.art !== "text" || (a.text ?? "") !== "")
                    an.push(Object.assign({ q: q, s: s }, a));
        }
        sicherRuf.rufe(["orchard-vorschau", "sichern", "-"], JSON.stringify({ pfad: pfad, ueberschreiben: ueberschreiben, seiten: seiten.map(s => ({ q: s.q, s: s.s, drehen: s.drehen })), anmerkungen: an, felder: werte }));
        melde(Sprache.t("Wird gesichert …", "Saving …"));
    }
    Ruf {
        id: sicherRuf
        reihe: true
        onZeile: o => {
            if (!o.pfad)
                return;
            const neu = o.pfad !== wurzel.pfad;
            wurzel.geaendert = false;
            wurzel.oeffne(o.pfad);
            wurzel.melde(neu ? Sprache.t("Gesichert als „%1“", "Saved as “%1”").arg(o.pfad.replace(/^.*\//, "")) : Sprache.t("Gesichert", "Saved"));
        }
        onFertig: (code, m) => {
            if (code !== 0) {
                wurzel.melde(m);
                wurzel.sichernAbgebrochen();
            }
        }
    }

    // --- Suche ------------------------------------------------------------------------------------------
    onSuchTextChanged: suchPause.restart()
    Timer {
        id: suchPause
        interval: 280
        onTriggered: {
            if (wurzel.art !== "pdf" || wurzel.suchText.trim().length < 2) {
                wurzel.treffer = [];
                wurzel.trefferStelle = -1;
                return;
            }
            suchRuf.rufe(["orchard-vorschau", "suche", "-"], JSON.stringify({ pfad: wurzel.pfad, text: wurzel.suchText }));
        }
    }
    Ruf {
        id: suchRuf
        onZeile: o => {
            if (!o.treffer)
                return;
            wurzel.treffer = o.treffer;
            wurzel.trefferStelle = o.treffer.length > 0 ? 0 : -1;
            wurzel.zeigeTreffer();
        }
    }
    function trefferAuf(n) {
        stand;
        const l = [];
        treffer.forEach((t, i) => {
            if (t.seite === n)
                for (const r of t.r)
                    l.push({ r: r, aktuell: i === trefferStelle });
        });
        return l;
    }
    function weiterTreffer(um) {
        if (treffer.length === 0)
            return;
        trefferStelle = (trefferStelle + um + treffer.length) % treffer.length;
        zeigeTreffer();
    }
    function zeigeTreffer() {
        const t = treffer[trefferStelle];
        if (!t)
            return;
        const i = seiten.findIndex(s => s.q === pfad && s.s === t.seite - 1);
        if (i < 0)
            return;
        liste.positionViewAtIndex(i, ListView.Beginning);
        const s = seiten[i];
        // Die Fundstelle etwa ins obere Drittel
        const y = (s.drehen === 0 ? t.r[0][1] * s.h : 0) * massstab;
        liste.contentY = Math.max(0, Math.min(liste.contentHeight - liste.height, liste.contentY + y - liste.height / 3));
    }

    // --- Ansicht ---------------------------------------------------------------------------------------
    function zeigeSeite(i) {
        aktuelleSeite = i;
        liste.positionViewAtIndex(i, ListView.Beginning);
    }
    function zoomeUm(f) {
        const mitte = (liste.contentY + liste.height / 2) / Math.max(1, liste.contentHeight);
        zoom = Math.max(0.2, Math.min(6, zoom * f));
        Qt.callLater(() => liste.contentY = Math.max(0, mitte * liste.contentHeight - liste.height / 2));
    }
    function oeffneWahl() {
        dateiwahl.oeffne(pfad !== "" ? pfad.slice(0, pfad.lastIndexOf("/")) : "");
    }
    function einfuegenWahl(bei) {
        _einfuegenBei = bei;
        einfuegWahl.oeffne(pfad.slice(0, pfad.lastIndexOf("/")));
    }
    function melde(t) {
        meldung = t;
        meldungWeg.restart();
    }
    function zurueckFokus() {
        (art === "bild" && bildTeil ? bildTeil : liste).forceActiveFocus();
    }
    function waehleWerkzeug(w) {
        if (w === "unterschrift") {
            unterschriften.waehle();
            return;
        }
        werkzeug = w;
        auswahlWeg();
    }
    function kopiereAuswahl() {
        if (auswahlText !== "") {
            Quickshell.execDetached(["wl-copy", "--", auswahlText]);
            melde(Sprache.t("Text kopiert", "Text copied"));
        }
    }
    function loescheGewaehltes() {
        if (gewaehlt.i >= 0)
            entferne(gewaehlt.k, gewaehlt.i);
    }
    Timer {
        id: meldungWeg
        interval: 3200
        onTriggered: wurzel.meldung = ""
    }

    Keys.onPressed: k => {
        const strg = k.modifiers & Qt.ControlModifier;
        if (strg && k.key === Qt.Key_S)
            sichern(k.modifiers & Qt.ShiftModifier ? "kopie" : "");
        else if (strg && k.key === Qt.Key_O)
            oeffneWahl();
        else if (art !== "pdf") {
            k.accepted = false;
            return;
        } else if (strg && k.key === Qt.Key_Z)
            zurueck();
        else if (strg && k.key === Qt.Key_C)
            kopiereAuswahl();
        else if (strg && (k.key === Qt.Key_Plus || k.key === Qt.Key_Equal))
            zoomeUm(1.2);
        else if (strg && k.key === Qt.Key_Minus)
            zoomeUm(1 / 1.2);
        else if (strg && k.key === Qt.Key_0)
            zoom = 1;
        else if (k.key === Qt.Key_Delete || k.key === Qt.Key_Backspace)
            loescheGewaehltes();
        else if (k.key === Qt.Key_Escape) {
            werkzeug = "auswahl";
            gewaehlt = { k: "", i: -1 };
            auswahlWeg();
        } else if (k.key === Qt.Key_PageDown || k.key === Qt.Key_Space && !(k.modifiers & Qt.ShiftModifier))
            liste.contentY = Math.min(liste.contentHeight - liste.height, liste.contentY + liste.height * 0.9);
        else if (k.key === Qt.Key_PageUp || k.key === Qt.Key_Space)
            liste.contentY = Math.max(0, liste.contentY - liste.height * 0.9);
        else if (k.key === Qt.Key_Home)
            zeigeSeite(0);
        else if (k.key === Qt.Key_End)
            zeigeSeite(seiten.length - 1);
        else
            return;
        k.accepted = true;
    }

    // Seitenleiste mit Miniaturen
    Rectangle {
        id: leiste
        visible: wurzel.seitenleiste
        width: visible ? 172 : 0
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.left: parent.left
        color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.025) : Qt.rgba(0, 0, 0, 0.025)
        Rectangle {
            anchors.right: parent.right
            width: 1
            height: parent.height
            color: Optik.linie
        }
        Miniaturen {
            anchors.fill: parent
            vorschau: wurzel
            onMenue: (i, x, y) => seitenMenue.zeige(x, y, [
                    { symbol: "rotate_left", text: Sprache.t("Nach links drehen", "Rotate left"), tun: () => wurzel.dreheSeite(i, -90) },
                    { symbol: "rotate_right", text: Sprache.t("Nach rechts drehen", "Rotate right"), tun: () => wurzel.dreheSeite(i, 90) },
                    null,
                    { symbol: "note_add", text: Sprache.t("Seiten aus PDF einfügen …", "Insert pages from PDF …"), tun: () => {
                            wurzel._einfuegenBei = i + 1;
                            einfuegWahl.oeffne(wurzel.pfad.slice(0, wurzel.pfad.lastIndexOf("/")));
                        } },
                    { symbol: "content_copy", text: Sprache.t("Text der Seite kopieren", "Copy text of the page"), tun: () => textRuf.rufe(["orchard-vorschau", "text", "-"], JSON.stringify({ pfad: wurzel.seiten[i].q, seite: wurzel.seiten[i].s + 1 })) },
                    null,
                    { symbol: "delete", text: Sprache.t("Seite löschen", "Delete page"), gefahr: true, aus: wurzel.seiten.length <= 1, tun: () => wurzel.loescheSeite(i) }
                ], 270)
        }
    }
    Ruf {
        id: textRuf
        onZeile: o => {
            if (o.text !== undefined) {
                Quickshell.execDetached(["wl-copy", "--", o.text]);
                wurzel.melde(Sprache.t("Text kopiert", "Text copied"));
            }
        }
    }

    // Seiten
    ListView {
        id: liste
        visible: wurzel.art === "pdf" && wurzel.seiten.length > 0
        anchors {
            left: leiste.right
            right: parent.right
            top: parent.top
            bottom: parent.bottom
        }
        clip: true
        focus: true
        topMargin: wurzel.markieren ? 64 : 12
        bottomMargin: 24
        cacheBuffer: 600
        boundsBehavior: Flickable.StopAtBounds
        interactive: wurzel.werkzeug === "auswahl" && wurzel.gewaehlt.i < 0
        model: wurzel.seiten
        delegate: Seite {
            vorschau: wurzel
        }
        onContentYChanged: {
            const i = indexAt(width / 2, contentY + height / 3);
            if (i >= 0)
                wurzel.aktuelleSeite = i;
        }
        // Mausrad scrollt auch beim Zeichnen; mit Strg zoomt es
        WheelHandler {
            acceptedModifiers: Qt.ControlModifier
            onWheel: e => wurzel.zoomeUm(e.angleDelta.y > 0 ? 1.1 : 1 / 1.1)
        }
        WheelHandler {
            acceptedModifiers: Qt.NoModifier
            enabled: !liste.interactive
            onWheel: e => liste.contentY = Math.max(-liste.topMargin, Math.min(liste.contentHeight - liste.height, liste.contentY - e.angleDelta.y))
        }
        PinchHandler {
            target: null
            onActiveScaleChanged: wurzel.zoom = Math.max(0.2, Math.min(6, wurzel.zoom * (1 + (activeScale - 1) * 0.08)))
        }
    }

    // Bild
    Loader {
        id: bildLader
        active: wurzel.art === "bild"
        anchors.fill: parent
        focus: active
        sourceComponent: BildTeil {
            vorschau: wurzel
        }
    }

    // Markierleiste
    Markierleiste {
        visible: wurzel.markieren && wurzel.art === "pdf"
        anchors.horizontalCenter: liste.horizontalCenter
        y: 10
        z: 20
        werkzeug: wurzel.werkzeug
        farbe: wurzel.farbe
        breite: wurzel.breite
        rueckgaengig: wurzel._verlauf.length > 0
        loeschbar: wurzel.gewaehlt.i >= 0
        onGewaehlt: w => wurzel.waehleWerkzeug(w)
        onFarbeGewaehlt: f => {
            wurzel.farbe = f;
            const g = wurzel.gewaehlt;
            const a = (wurzel.anmerkungen[g.k] ?? [])[g.i];
            if (a && a.art !== "markierung") {
                const n = Werkzeug.kopie(a);
                n.farbe = String(f);
                wurzel.aendere(g.k, g.i, n);
            } else if (a)
                wurzel.markierFarbe = f;
            if (wurzel.werkzeug === "markieren")
                wurzel.markierFarbe = f;
        }
        onBreiteGewaehlt: b => {
            wurzel.breite = b;
            const g = wurzel.gewaehlt;
            const a = (wurzel.anmerkungen[g.k] ?? [])[g.i];
            if (a && a.breite !== undefined) {
                const n = Werkzeug.kopie(a);
                n.breite = b;
                wurzel.aendere(g.k, g.i, n);
            }
        }
        onZurueck: wurzel.zurueck()
        onLoeschen: wurzel.loescheGewaehltes()
    }

    // Leer: Datei öffnen, zuletzt geöffnet
    Column {
        anchors.centerIn: parent
        visible: wurzel.pfad === ""
        spacing: 22
        width: Math.min(420, parent.width - 48)
        Leer {
            anchors.horizontalCenter: parent.horizontalCenter
            symbol: "picture_as_pdf"
            titel: Sprache.t("PDF oder Bild öffnen", "Open a PDF or an image")
            text: Sprache.t("Hierher ziehen oder auswählen. Ansehen, markieren, unterschreiben und ausfüllen.", "Drag it here or choose one. View, mark up, sign and fill in.")
            knopf: Sprache.t("Datei öffnen …", "Open file …")
            knopfSymbol: "folder_open"
            onGedrueckt: dateiwahl.oeffne("")
        }
        Column {
            visible: wurzel.zuletzt.length > 0
            width: parent.width
            spacing: 2
            Schrift {
                text: Sprache.t("Zuletzt geöffnet", "Recently opened")
                leise: true
                font.weight: Font.DemiBold
                bottomPadding: 4
            }
            Repeater {
                model: wurzel.zuletzt.slice(0, 6)
                LeistenZeile {
                    required property string modelData
                    width: parent.width
                    symbol: /\.pdf$/i.test(modelData) ? "picture_as_pdf" : "image"
                    text: modelData.replace(/^.*\//, "")
                    zusatz: modelData.slice(0, modelData.lastIndexOf("/")).replace(wurzel.heim, "~")
                    onGewaehlt: wurzel.oeffne(modelData)
                }
            }
        }
    }
    Schrift {
        anchors.centerIn: parent
        visible: wurzel.laedt
        text: Sprache.t("Wird geöffnet …", "Opening …")
        leise: true
    }
    Leer {
        anchors.centerIn: parent
        visible: wurzel.fehler !== "" && !wurzel.laedt
        warnt: true
        symbol: "error"
        titel: Sprache.t("Lässt sich nicht öffnen", "Cannot be opened")
        text: wurzel.fehler
        knopf: Sprache.t("Andere Datei …", "Other file …")
        onGedrueckt: dateiwahl.oeffne("")
    }
    DropArea {
        anchors.fill: parent
        z: -1
        keys: ["text/uri-list"]
        onDropped: d => {
            if (d.urls.length > 0)
                wurzel.oeffne(String(d.urls[0]));
        }
    }

    // Meldung unten
    Rectangle {
        visible: wurzel.meldung !== ""
        z: 30
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 22
        width: meldungText.implicitWidth + 36
        height: 40
        radius: 20
        color: Optik.dunkel ? Qt.tint(Rahmen.inhalt, Qt.rgba(1, 1, 1, 0.08)) : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        Schrift {
            id: meldungText
            anchors.centerIn: parent
            text: wurzel.meldung
        }
    }

    // Seitenzahl unten rechts beim Blättern
    Rectangle {
        visible: wurzel.art === "pdf" && wurzel.seiten.length > 1 && liste.moving
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.margins: 18
        width: seitenZahl.implicitWidth + 24
        height: 30
        radius: 15
        color: Qt.rgba(0, 0, 0, 0.6)
        Schrift {
            id: seitenZahl
            anchors.centerIn: parent
            color: "#ffffff"
            text: Sprache.t("Seite %1 von %2", "Page %1 of %2").arg(wurzel.aktuelleSeite + 1).arg(wurzel.seiten.length)
        }
    }

    D.Menue {
        id: seitenMenue
    }
    Rueckfrage {
        id: frage
    }
    Dateiwahl {
        id: dateiwahl
        filter: ["*.pdf", "*.PDF", "*.png", "*.jpg", "*.jpeg", "*.JPG", "*.webp", "*.gif", "*.bmp", "*.tif", "*.tiff"]
        onGewaehlt: p => wurzel.oeffne(p)
    }
    Dateiwahl {
        id: einfuegWahl
        titel: Sprache.t("Seiten aus PDF einfügen", "Insert pages from PDF")
        filter: ["*.pdf", "*.PDF"]
        onGewaehlt: p => wurzel.einfuegen(p, wurzel._einfuegenBei)
    }
    Unterschriften {
        id: unterschriften
        onGewaehlt: u => {
            wurzel.unterschrift = u;
            wurzel.werkzeug = "unterschrift";
            wurzel.melde(Sprache.t("Auf die Seite klicken, wo die Unterschrift hin soll", "Click on the page where the signature should go"));
        }
    }
    D.Blatt {
        id: sichernBlatt
        titel: Sprache.t("„%1“ sichern", "Save “%1”").arg(wurzel.name)
        Schrift {
            width: parent.width
            wrapMode: Text.Wrap
            leise: true
            text: Sprache.t("Als Kopie bleibt das Original, wie es war. Ersetzen schreibt die Änderungen in die Datei selbst.", "A copy leaves the original as it was. Replace writes the changes into the file itself.")
        }
        Row {
            anchors.right: parent.right
            spacing: 8
            Knopf {
                flach: true
                text: Sprache.t("Abbrechen", "Cancel")
                onGedrueckt: {
                    sichernBlatt.zu();
                    wurzel.sichernAbgebrochen();
                }
            }
            Knopf {
                text: Sprache.t("Original ersetzen", "Replace original")
                onGedrueckt: {
                    sichernBlatt.zu();
                    wurzel._sichere(true);
                }
            }
            Knopf {
                aktiv: true
                symbol: "file_copy"
                text: Sprache.t("Als Kopie", "As a copy")
                onGedrueckt: {
                    sichernBlatt.zu();
                    wurzel._sichere(false);
                }
            }
        }
    }
}
