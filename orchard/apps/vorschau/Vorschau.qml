import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "../dateien" as D
import "werkzeug.js" as Werkzeug

// Vorschau: PDFs und Bilder. PDF: Seiten untereinander, Seitenleiste mit Reitern (Miniaturen mit Mehrfachauswahl,
// Inhaltsverzeichnis, Suchtreffer mit Textausschnitt, Notizen), Suche im Text, Text auswählen und kopieren,
// hervorheben, Notizen, Text, Formen, Zeichnen, Unterschrift, Formulare ausfüllen, Seiten drehen, löschen,
// umordnen, aus anderen PDFs einfügen und als Auszug oder Bilder exportieren. Merkt sich, wo man zuletzt las.
// Bilder: siehe Bildbearbeitung.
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
    property var inhalt: [] // Lesezeichen der Datei: [{titel, seite, tiefe}]
    property var angaben: ({}) // Titel, Autor, Größe … (pdfinfo)
    property bool formular: false
    property var auswahl: [] // in den Miniaturen gewählte Seiten (Index)
    property string reiter: "seiten" // Seitenleiste: seiten, inhalt, treffer, notizen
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
    readonly property bool seitenleiste: Einstellungen.wert("vorschau.seitenleiste", true) === true && art === "pdf" && seiten.length > 0 && (seiten.length > 1 || inhalt.length > 0 || suchText.trim().length >= 2 || anmerkungsListe.length > 0)
    readonly property int leistenBreite: Math.max(160, Math.min(320, Number(Einstellungen.wert("vorschau.leisteBreite", 200)) || 200))
    // Treffer je Seite der geöffneten Datei (für die Marken an den Miniaturen)
    readonly property var trefferJeSeite: {
        const m = {};
        for (const t of treffer)
            m[t.seite] = (m[t.seite] ?? 0) + 1;
        return m;
    }
    // Alle Anmerkungen in Seitenfolge, für den Reiter „Notizen“
    readonly property var anmerkungsListe: {
        stand;
        const namen = { markierung: ["ink_highlighter", "Hervorhebung", "Highlight"], notiz: ["sticky_note_2", "Notiz", "Note"], text: ["title", "Text", "Text"], rechteck: ["rectangle", "Rechteck", "Rectangle"], ellipse: ["circle", "Ellipse", "Ellipse"], pfeil: ["arrow_outward", "Pfeil", "Arrow"], linie: ["horizontal_rule", "Linie", "Line"], stift: ["draw", "Zeichnung", "Drawing"], unterschrift: ["signature", "Unterschrift", "Signature"] };
        const l = [];
        seiten.forEach((sd, n) => {
            const k = sd.q + "|" + sd.s;
            (anmerkungen[k] ?? []).forEach((a, i) => {
                const nm = namen[a.art] ?? ["edit", a.art, a.art];
                const t = String(a.text ?? "").replace(/\s+/g, " ").trim();
                if (a.art === "text" && t === "")
                    return;
                l.push({ k: k, i: i, seite: n, symbol: nm[0], farbe: String(a.farbe ?? "#ffd84a"), hell: a.art === "markierung" || a.art === "notiz", titel: t !== "" ? (t.length > 90 ? t.slice(0, 89) + "…" : t) : Sprache.t(nm[1], nm[2]) });
            });
        });
        return l;
    }
    readonly property var bildTeil: bildLader.item
    signal auswahlWeg
    signal zuFokus
    signal zuSeitenfeld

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
        inhalt = [];
        angaben = {};
        formular = false;
        auswahl = [];
        reiter = "seiten";
        treffer = [];
        trefferStelle = -1;
        _verlauf = [];
        geaendert = false;
        zoom = 1;
        aktuelleSeite = 0;
        gewaehlt = { k: "", i: -1 };
        merkePosition();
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
            wurzel.angaben = o.angaben ?? {};
            wurzel.formular = o.formular === true;
            wurzel.laedt = false;
            if (o.formular)
                feldRuf.rufe(["orchard-vorschau", "felder", "-"], JSON.stringify({ pfad: wurzel.pfad }));
            inhaltRuf.rufe(["orchard-vorschau", "inhalt", "-"], JSON.stringify({ pfad: wurzel.pfad }));
            wurzel.stellePositionHer();
            liste.forceActiveFocus();
        }
        onFertig: (code, m) => {
            wurzel.laedt = false;
            if (code !== 0)
                wurzel.fehler = m;
        }
    }
    Ruf {
        id: inhaltRuf
        onZeile: o => {
            if (Array.isArray(o.inhalt))
                wurzel.inhalt = o.inhalt;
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
        // Erst gelesen, dann geschrieben: sonst überschreibt das erste Öffnen beim Start die ganze Liste.
        property bool geladen: false
        property bool offen: false
        function fertig() {
            geladen = true;
            if (offen)
                Qt.callLater(() => zuletztDatei.setText(JSON.stringify(wurzel.zuletzt))); // nicht mitten im Lesen schreiben
            offen = false;
        }
        onLoaded: {
            if (!geladen)
                try {
                    const l = JSON.parse(text());
                    if (Array.isArray(l))
                        wurzel.zuletzt = wurzel.zuletzt.concat(l.filter(x => typeof x === "string" && !wurzel.zuletzt.includes(x))).slice(0, 12);
                } catch (e) {}
            fertig();
        }
        onLoadFailed: fertig()
    }
    function merkeZuletzt(p) {
        zuletzt = [p].concat(zuletzt.filter(x => x !== p)).slice(0, 12);
        if (zuletztDatei.geladen)
            zuletztDatei.setText(JSON.stringify(zuletzt));
        else
            zuletztDatei.offen = true;
    }

    // Leseposition je Datei (Seite und Zoom), nur auf diesem Gerät; die letzten 60 Dateien.
    property var positionen: ({})
    readonly property bool positionMerken: Einstellungen.wert("vorschau.position", true) === true
    FileView {
        id: positionDatei
        path: Einstellungen.zustandOrdner + "/vorschau-position.json"
        printErrors: false
        atomicWrites: true
        property bool geladen: false
        onLoaded: {
            if (geladen)
                return;
            geladen = true;
            try {
                const o = JSON.parse(text());
                wurzel.positionen = o && typeof o === "object" && !Array.isArray(o) ? o : {};
            } catch (e) {}
            // Die Datei war schneller offen als die Liste: jetzt noch an die gemerkte Stelle
            if (wurzel.art === "pdf" && wurzel.seiten.length > 0 && wurzel.aktuelleSeite === 0)
                wurzel.stellePositionHer();
        }
        onLoadFailed: geladen = true
    }
    function merkePosition() {
        if (!positionMerken || !positionDatei.geladen || art !== "pdf" || seiten.length === 0)
            return;
        const n = {};
        n[pfad] = { s: aktuelleSeite, z: Math.round(zoom * 100) / 100, t: Date.now() };
        for (const k of Object.keys(positionen).filter(k => k !== pfad).sort((a, b) => (positionen[b].t ?? 0) - (positionen[a].t ?? 0)).slice(0, 59))
            n[k] = positionen[k];
        // Erste Seite in normaler Größe muss man sich nicht merken
        if (aktuelleSeite === 0 && Math.abs(zoom - 1) < 0.01)
            delete n[pfad];
        positionen = n;
        positionDatei.setText(JSON.stringify(n));
    }
    function stellePositionHer() {
        const p = positionen[pfad];
        if (!positionMerken || !p || !(p.s > 0 || Math.abs((p.z ?? 1) - 1) > 0.01))
            return;
        zoom = Math.max(0.2, Math.min(6, Number(p.z) || 1));
        const s = Math.max(0, Math.min(seiten.length - 1, p.s | 0));
        Qt.callLater(() => {
            zeigeSeite(s);
            if (s > 0)
                melde(Sprache.t("Weiter auf Seite %1", "Continuing on page %1").arg(s + 1));
        });
    }
    onAktuelleSeiteChanged: if (positionMerken && art === "pdf")
        positionPause.restart()
    onZoomChanged: if (positionMerken && art === "pdf")
        positionPause.restart()
    Timer {
        id: positionPause
        interval: 2500
        onTriggered: wurzel.merkePosition()
    }
    Component.onDestruction: if (positionPause.running)
        merkePosition()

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
        auswahl = [];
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
        loescheSeiten([i]);
    }
    // Mehrere Seiten auf einmal (Mehrfachauswahl in den Miniaturen): ein Schritt zum Widerrufen.
    function dreheSeiten(liste, um) {
        if (liste.length === 0)
            return;
        _merke();
        const l = seiten.slice();
        for (const i of liste)
            if (l[i])
                l[i] = Object.assign({}, l[i], { drehen: ((l[i].drehen + um) % 360 + 360) % 360 });
        seiten = l;
    }
    function loescheSeiten(liste) {
        const weg = liste.filter(i => i >= 0 && i < seiten.length);
        if (weg.length === 0)
            return;
        if (weg.length >= seiten.length) {
            melde(Sprache.t("Die letzte Seite bleibt.", "The last page stays."));
            return;
        }
        _merke();
        seiten = seiten.filter((s, i) => !weg.includes(i));
        auswahl = [];
        aktuelleSeite = Math.min(aktuelleSeite, seiten.length - 1);
        if (weg.length > 1)
            melde(Sprache.t("%1 Seiten gelöscht", "%1 pages deleted").arg(weg.length));
    }
    function verschiebeSeite(von, nach) {
        if (von === nach || von < 0)
            return;
        _merke();
        const l = seiten.slice(), s = l.splice(von, 1)[0];
        l.splice(nach, 0, s);
        seiten = l;
        auswahl = [];
        aktuelleSeite = nach;
    }
    // Klick in den Miniaturen: allein, mit Strg dazu/weg, mit Umschalt bis hierher
    function waehleSeite(i, mods) {
        if (mods & Qt.ControlModifier)
            auswahl = auswahl.includes(i) ? auswahl.filter(x => x !== i) : auswahl.concat([i]).sort((a, b) => a - b);
        else if (mods & Qt.ShiftModifier) {
            const von = Math.min(aktuelleSeite, i), bis = Math.max(aktuelleSeite, i), l = [];
            for (let n = von; n <= bis; n++)
                l.push(n);
            auswahl = l;
        } else
            auswahl = [];
        if (!(mods & (Qt.ControlModifier | Qt.ShiftModifier)))
            zeigeSeite(i);
    }
    // Die Seiten, auf die eine Sammelaktion wirkt: die Auswahl, wenn i dazugehört, sonst nur i.
    function seitenFuer(i) {
        return auswahl.length > 1 && auswahl.includes(i) ? auswahl.slice() : [i];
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
            wurzel.auswahl = [];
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
    function _alleAnmerkungen() {
        const an = [];
        for (const k of Object.keys(anmerkungen)) {
            const t = k.lastIndexOf("|"), q = k.slice(0, t), s = +k.slice(t + 1);
            for (const a of anmerkungen[k])
                if (a.art !== "text" || (a.text ?? "") !== "")
                    an.push(Object.assign({ q: q, s: s }, a));
        }
        return an;
    }
    function _sichere(ueberschreiben) {
        sicherRuf.rufe(["orchard-vorschau", "sichern", "-"], JSON.stringify({ pfad: pfad, ueberschreiben: ueberschreiben, seiten: seiten.map(s => ({ q: s.q, s: s.s, drehen: s.drehen })), anmerkungen: _alleAnmerkungen(), felder: werte }));
        melde(Sprache.t("Wird gesichert …", "Saving …"));
    }
    // Export: gewählte Seiten (Index in der gezeigten Folge) mit allen Änderungen als Auszug-PDF oder als Bilder.
    // Das Original und die offene Bearbeitung bleiben, wie sie sind.
    function exportiere(format, liste, dpi) {
        const nr = (liste && liste.length ? liste : seiten.map((s, i) => i)).filter(i => i >= 0 && i < seiten.length);
        if (art !== "pdf" || nr.length === 0)
            return;
        exportRuf.rufe(["orchard-vorschau", "export", "-"], JSON.stringify({ pfad: pfad, format: format, dpi: dpi ?? Number(Einstellungen.wert("vorschau.exportDpi", 150)), seiten: nr.map(i => ({ q: seiten[i].q, s: seiten[i].s, drehen: seiten[i].drehen })), anmerkungen: _alleAnmerkungen(), felder: werte }));
        melde(Sprache.t("Wird exportiert …", "Exporting …"));
    }
    property string letzterExport: ""
    Ruf {
        id: exportRuf
        reihe: true
        onZeile: o => {
            if (!o.dateien)
                return;
            wurzel.letzterExport = o.pfad;
            wurzel.melde(o.dateien.length === 1 ? Sprache.t("Exportiert als „%1“", "Exported as “%1”").arg(o.pfad.replace(/^.*\//, "")) : Sprache.t("%1 Bilder exportiert", "%1 images exported").arg(o.dateien.length));
        }
        onFertig: (code, m) => {
            if (code !== 0)
                wurzel.melde(m);
        }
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
            if (Einstellungen.wert("vorschau.trefferLeiste", true) === true)
                wurzel.reiter = "treffer";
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
    // Seitenzahl in der Datei (1…) der gezeigten Seite i, 0 bei eingefügten Seiten aus anderen PDFs
    function seiteInDatei(i) {
        const s = seiten[i];
        return s && s.q === pfad ? s.s + 1 : 0;
    }
    function zeigeDateiSeite(n) {
        const i = seiten.findIndex(s => s.q === pfad && s.s === n - 1);
        if (i >= 0)
            zeigeSeite(i);
    }
    function zeigeAnmerkung(e) {
        zeigeSeite(e.seite);
        werkzeug = "auswahl";
        gewaehlt = { k: e.k, i: e.i };
    }
    function zeigeInfo() {
        if (art === "pdf") {
            exportLader.active = false;
            infoLader.active = true;
            infoLader.item.auf();
        }
    }
    function html(t) {
        return String(t).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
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
        else if (strg && k.key === Qt.Key_G)
            zuSeitenfeld();
        else if (strg && k.key === Qt.Key_I)
            zeigeInfo();
        else if (strg && k.key === Qt.Key_E)
            exportBlattAuf();
        else if (strg && k.key === Qt.Key_A && auswahlText === "")
            auswahl = seiten.map((s, i) => i);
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
        width: visible ? wurzel.leistenBreite : 0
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
        Seitenleiste {
            anchors.fill: parent
            anchors.rightMargin: 1
            vorschau: wurzel
            onMenue: (i, x, y) => {
                const l = wurzel.seitenFuer(i), mehr = l.length > 1;
                seitenMenue.zeige(x, y, [
                    { symbol: "rotate_left", text: mehr ? Sprache.t("%1 Seiten nach links drehen", "Rotate %1 pages left").arg(l.length) : Sprache.t("Nach links drehen", "Rotate left"), tun: () => wurzel.dreheSeiten(l, -90) },
                    { symbol: "rotate_right", text: mehr ? Sprache.t("%1 Seiten nach rechts drehen", "Rotate %1 pages right").arg(l.length) : Sprache.t("Nach rechts drehen", "Rotate right"), tun: () => wurzel.dreheSeiten(l, 90) },
                    null,
                    { symbol: "picture_as_pdf", text: mehr ? Sprache.t("%1 Seiten als neue PDF", "%1 pages as a new PDF").arg(l.length) : Sprache.t("Seite als neue PDF", "Page as a new PDF"), tun: () => wurzel.exportiere("pdf", l) },
                    { symbol: "image", text: mehr ? Sprache.t("%1 Seiten als Bilder", "%1 pages as images").arg(l.length) : Sprache.t("Seite als Bild", "Page as an image"), tun: () => wurzel.exportiere("png", l) },
                    null,
                    { symbol: "note_add", text: Sprache.t("Seiten aus PDF einfügen …", "Insert pages from PDF …"), tun: () => {
                            wurzel._einfuegenBei = i + 1;
                            einfuegWahl.oeffne(wurzel.pfad.slice(0, wurzel.pfad.lastIndexOf("/")));
                        } },
                    { symbol: "content_copy", text: Sprache.t("Text der Seite kopieren", "Copy text of the page"), tun: () => textRuf.rufe(["orchard-vorschau", "text", "-"], JSON.stringify({ pfad: wurzel.seiten[i].q, seite: wurzel.seiten[i].s + 1 })) },
                    null,
                    { symbol: "delete", text: mehr ? Sprache.t("%1 Seiten löschen", "Delete %1 pages").arg(l.length) : Sprache.t("Seite löschen", "Delete page"), gefahr: true, aus: l.length >= wurzel.seiten.length, tun: () => wurzel.loescheSeiten(l) }
                ], 280);
            }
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
                stufe: "abschnitt"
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
    // Export: Format, welche Seiten, Auflösung für Bilder (Blatt erst bei Bedarf gebaut)
    property string exportFormat: "pdf"
    property string exportSeiten: "alle"
    function exportBlattAuf() {
        if (art === "bild") {
            bildTeil?.exportieren();
            return;
        }
        if (art !== "pdf" || seiten.length === 0)
            return;
        exportSeiten = auswahl.length > 1 ? "auswahl" : "alle";
        infoLader.active = false;
        exportLader.active = true;
        exportLader.item.auf();
    }
    Loader {
        id: exportLader
        active: false
        anchors.fill: parent
        z: 90
        sourceComponent: Component {
            D.Blatt {
                id: exportBlatt
                onGeschlossen: Qt.callLater(() => exportLader.active = false)
                titel: Sprache.t("Exportieren", "Export")
                breite: 460
                Schrift {
                    stufe: "abschnitt"
                    text: Sprache.t("Format", "Format")
                }
                Segmente {
                    werte: [["pdf", "PDF", "PDF", "picture_as_pdf"], ["png", "PNG", "PNG", "image"], ["jpeg", "JPEG", "JPEG", "photo"]]
                    wert: wurzel.exportFormat
                    onGewaehlt: id => wurzel.exportFormat = id
                }
                Schrift {
                    stufe: "abschnitt"
                    text: Sprache.t("Seiten", "Pages")
                }
                Segmente {
                    werte: wurzel.auswahl.length > 1 ? [["alle", "Alle", "All"], ["aktuelle", "Diese Seite", "This page"], ["auswahl", "%1 gewählte".arg(wurzel.auswahl.length), "%1 selected".arg(wurzel.auswahl.length)]] : [["alle", "Alle (%1)".arg(wurzel.seiten.length), "All (%1)".arg(wurzel.seiten.length)], ["aktuelle", "Seite %1".arg(wurzel.aktuelleSeite + 1), "Page %1".arg(wurzel.aktuelleSeite + 1)]]
                    wert: wurzel.exportSeiten
                    onGewaehlt: id => wurzel.exportSeiten = id
                }
                Schrift {
                    visible: wurzel.exportFormat !== "pdf"
                    stufe: "abschnitt"
                    text: Sprache.t("Auflösung", "Resolution")
                }
                Segmente {
                    visible: wurzel.exportFormat !== "pdf"
                    werte: [["72", "72 dpi", "72 dpi"], ["150", "150 dpi", "150 dpi"], ["300", "300 dpi", "300 dpi"]]
                    wert: String(Einstellungen.wert("vorschau.exportDpi", 150))
                    onGewaehlt: id => Einstellungen.setze("vorschau.exportDpi", Number(id))
                }
                Schrift {
                    width: parent.width
                    wrapMode: Text.Wrap
                    stufe: "klein"
                    text: wurzel.exportFormat === "pdf" ? Sprache.t("Eine neue PDF „… (Auszug)“ neben dem Original – mit allen Markierungen, Drehungen und Formularwerten.", "A new PDF “… (extract)” next to the original – with all markup, rotations and form values.") : Sprache.t("Ein Bild je Seite neben dem Original – mit allen Markierungen.", "One image per page next to the original – with all markup.")
                }
                Row {
                    anchors.right: parent.right
                    spacing: 8
                    Knopf {
                        flach: true
                        text: Sprache.t("Abbrechen", "Cancel")
                        onGedrueckt: exportBlatt.zu()
                    }
                    Knopf {
                        aktiv: true
                        symbol: "ios_share"
                        text: Sprache.t("Exportieren", "Export")
                        onGedrueckt: {
                            exportBlatt.zu();
                            wurzel.exportiere(wurzel.exportFormat, wurzel.exportSeiten === "aktuelle" ? [wurzel.aktuelleSeite] : wurzel.exportSeiten === "auswahl" ? wurzel.auswahl : []);
                        }
                    }
                }
            }
        }
    }
    // Informationen zur Datei
    Loader {
        id: infoLader
        active: false
        anchors.fill: parent
        z: 90
        sourceComponent: Component {
            D.Blatt {
                id: infoBlatt
                onGeschlossen: Qt.callLater(() => infoLader.active = false)
                titel: wurzel.name
                breite: 460
                readonly property var zeilen: {
                    const a = wurzel.angaben, l = [];
                    const mb = n => n >= 1048576 ? (n / 1048576).toLocaleString(Qt.locale(), "f", 1) + " MB" : Math.max(1, Math.round(n / 1024)) + " KB";
                    if (a.titel)
                        l.push([Sprache.t("Titel", "Title"), a.titel]);
                    if (a.autor)
                        l.push([Sprache.t("Verfasser", "Author"), a.autor]);
                    if (a.thema)
                        l.push([Sprache.t("Thema", "Subject"), a.thema]);
                    l.push([Sprache.t("Seiten", "Pages"), String(wurzel.seiten.length)]);
                    if (a.groesse !== undefined)
                        l.push([Sprache.t("Größe", "Size"), mb(a.groesse)]);
                    if (wurzel.seiten.length > 0) {
                        const s = wurzel.seiten[0];
                        l.push([Sprache.t("Seitenmaß", "Page size"), Math.round(s.b * 0.3528) + " × " + Math.round(s.h * 0.3528) + " mm"]);
                    }
                    l.push([Sprache.t("Formular", "Form"), wurzel.formular ? Sprache.t("Ja, %1 Felder", "Yes, %1 fields").arg(wurzel.felder.length) : Sprache.t("Nein", "No")]);
                    l.push([Sprache.t("Inhaltsverzeichnis", "Contents"), wurzel.inhalt.length > 0 ? Sprache.t("%1 Einträge", "%1 entries").arg(wurzel.inhalt.length) : Sprache.t("Keins", "None")]);
                    if (a.erstellt)
                        l.push([Sprache.t("Erstellt", "Created"), a.erstellt]);
                    if (a.geaendert)
                        l.push([Sprache.t("Geändert", "Modified"), a.geaendert]);
                    if (a.ersteller)
                        l.push([Sprache.t("Erstellt mit", "Created with"), a.ersteller]);
                    if (a.programm)
                        l.push([Sprache.t("PDF erzeugt von", "PDF produced by"), a.programm]);
                    if (a.version)
                        l.push([Sprache.t("PDF-Version", "PDF version"), a.version]);
                    l.push([Sprache.t("Ordner", "Folder"), wurzel.pfad.slice(0, wurzel.pfad.lastIndexOf("/")).replace(wurzel.heim, "~")]);
                    return l;
                }
                Grid {
                    columns: 2
                    columnSpacing: 16
                    rowSpacing: 7
                    width: parent.width
                    Repeater {
                        model: infoBlatt.zeilen.length * 2
                        Schrift {
                            required property int index
                            readonly property var paar: infoBlatt.zeilen[Math.floor(index / 2)]
                            width: index % 2 ? parent.width - 136 : 120
                            stufe: index % 2 ? "text" : "klein"
                            horizontalAlignment: index % 2 ? Text.AlignLeft : Text.AlignRight
                            wrapMode: index % 2 ? Text.Wrap : Text.NoWrap
                            maximumLineCount: 3
                            text: paar ? paar[index % 2] : ""
                        }
                    }
                }
                Row {
                    anchors.right: parent.right
                    spacing: 8
                    Knopf {
                        flach: true
                        symbol: "folder_open"
                        text: Sprache.t("In Dateien zeigen", "Show in Files")
                        onGedrueckt: {
                            infoBlatt.zu();
                            Quickshell.execDetached(["orchard-app", "dateien", wurzel.pfad]);
                        }
                    }
                    Knopf {
                        aktiv: true
                        text: Sprache.t("Fertig", "Done")
                        onGedrueckt: infoBlatt.zu()
                    }
                }
            }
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
