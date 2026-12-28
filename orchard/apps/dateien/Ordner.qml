import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import "Pfad.js" as Pfad
import "Datum.js" as Datum

// Der offene Ordner: Inhalt, Auswahl, Verlauf und Reiter. Gelesen wird nur über den Helfer,
// damit ein toter Netzordner nie das Fenster anhält.
Scope {
    id: wurzel

    property bool sichtbar: true
    property var reiter: [{ pfad: "", verlauf: [], stelle: -1 }]
    property int offen: 0
    property string pfad: ""
    property var alle: []
    property bool laedt: false
    property int gelesen: 0
    property string fehler: ""
    property bool schreibbar: false
    property bool netz: false
    property real frei: 0
    property int versteckte: 0
    property string filter: ""
    property bool sucht: false      // zeigt Treffer aus allen Unterordnern
    property bool unvollstaendig: false
    property var auswahl: ({})
    property int stelle: -1         // Eintrag mit dem Tastaturrahmen
    property int anker: -1
    property var _neu: []
    property string _markiere: ""
    readonly property bool papierkorb: pfad === "papierkorb:"
    // Sammlungen ohne echten Ordner: eine Farbmarkierung oder „Zuletzt benutzt“
    readonly property bool sammlung: pfad.startsWith("markiert:") || pfad === "zuletzt:"
    // In einem Archiv (nur lesen): „archiv:/pfad/zum/archiv.zip!/innen"
    readonly property bool archiv: pfad.startsWith("archiv:")
    readonly property string archivDatei: archiv ? pfad.slice(7, pfad.indexOf("!", pfad.search(/\.(zip|jar|tar|tgz|tbz2|txz|gz|bz2|xz)!/i) + 1)) : ""
    property var anpassung: ({}) // Aussehen dieses Ordners (Ansicht), vom Helfer
    readonly property string ansicht: {
        const vorgabe = Einstellungen.wert("dateien.ansicht", "symbole");
        return papierkorb || sammlung || sucht || archiv || !Einstellungen.wert("dateien.ansichtJeOrdner", true) ? (vorgabe === "spalten" ? "liste" : vorgabe) : anpassung.ansicht ?? vorgabe;
    }
    readonly property bool zeigeVersteckte: Einstellungen.wert("dateien.versteckt", false)
    readonly property string sortierung: Einstellungen.wert("dateien.sortierung", "name")
    readonly property bool absteigend: Einstellungen.wert("dateien.absteigend", false)
    readonly property bool kannZurueck: reiter[offen].stelle > 0
    readonly property bool kannVor: reiter[offen].stelle < reiter[offen].verlauf.length - 1
    // Gruppen (Einstellung) nur in der Liste: dort trennt ein Kopf die Gruppen.
    readonly property string gruppierung: ansicht === "liste" ? Einstellungen.wert("dateien.gruppieren", "aus") : "aus"
    readonly property bool datumRelativ: Einstellungen.wert("dateien.datumRelativ", true)
    property double jetzt: Date.now() // beim Lesen gesetzt, damit „heute“ ohne Uhr im Hintergrund stimmt
    readonly property var liste: Datum.nachGruppen(ordne(alle, sucht ? "" : filter, sortierung, absteigend), gruppierung, jetzt)
    readonly property var gewaehlt: liste.filter(e => auswahl[ganz(e)] === true)
    signal zeige(int stelle)

    // Zeitangabe zum Anzeigen: „Heute, 09:12“, „Gestern, 18:03“, „Montag, 11:40“ oder das kurze Datum.
    function datum(sek) {
        if (!sek)
            return "–";
        const d = new Date(sek * 1000), loc = Sprache.gebiet;
        if (!datumRelativ)
            return d.toLocaleString(loc, Locale.ShortFormat);
        const zeit = d.toLocaleTimeString(loc, Locale.ShortFormat);
        switch (Datum.art(sek, jetzt)) {
        case "heute":
            return Sprache.t("Heute, %1", "Today, %1").arg(zeit);
        case "gestern":
            return Sprache.t("Gestern, %1", "Yesterday, %1").arg(zeit);
        case "wochentag":
            return loc.dayName(d.getDay(), Locale.LongFormat) + ", " + zeit;
        }
        return d.toLocaleString(loc, Locale.ShortFormat);
    }
    function gruppeVon(e) {
        return Datum.gruppe(e, gruppierung, jetzt);
    }
    function gruppenName(g) {
        return ({
                heute: Sprache.t("Heute", "Today"),
                gestern: Sprache.t("Gestern", "Yesterday"),
                woche: Sprache.t("Letzte 7 Tage", "Previous 7 days"),
                monat: Sprache.t("Letzte 30 Tage", "Previous 30 days"),
                jahr: Sprache.t("Dieses Jahr", "This year"),
                frueher: Sprache.t("Früher", "Earlier"),
                ohne: Sprache.t("Ohne Datum", "No date"),
                ordner: Sprache.t("Ordner", "Folders"),
                dokument: Sprache.t("Dokumente", "Documents"),
                pdf: "PDF",
                text: Sprache.t("Texte", "Text"),
                bild: Sprache.t("Bilder", "Images"),
                video: Sprache.t("Videos", "Videos"),
                musik: Sprache.t("Musik", "Audio"),
                archiv: Sprache.t("Archive", "Archives"),
                programm: Sprache.t("Programme", "Programs"),
                datei: Sprache.t("Andere", "Other"),
                besonders: Sprache.t("Gerätedateien", "Special files"),
                kaputt: Sprache.t("Links ins Leere", "Broken links")
            })[g] ?? g;
    }
    function ganz(e) {
        return e.pfad ?? Pfad.kind(pfad, e.name);
    }
    function ordne(a, f, nach, rueck) {
        let l = a;
        if (f.trim() !== "") {
            const t = f.trim().toLowerCase();
            l = l.filter(e => e.name.toLowerCase().indexOf(t) >= 0);
        }
        if (nach === "name" && !rueck)
            return l; // so kommt die Liste schon vom Helfer
        const r = rueck ? -1 : 1;
        // Ordner bleiben oben; gleiche Werte behalten die Reihenfolge nach Namen.
        const wert = { groesse: (x, y) => x.groesse - y.groesse, zeit: (x, y) => x.zeit - y.zeit, art: (x, y) => x.art < y.art ? -1 : x.art > y.art ? 1 : 0 }[nach];
        return l.map((e, i) => ({ e: e, i: i })).sort((x, y) => (x.e.art !== "ordner") - (y.e.art !== "ordner") || (wert ? r * wert(x.e, y.e) || x.i - y.i : r * (x.i - y.i))).map(x => x.e);
    }

    // --- Wege ---
    function gehe(p, markiere) {
        _starte(p, markiere ?? "", true);
    }
    function _starte(p, markiere, merken) {
        if (p === "")
            return;
        sucht = false;
        filter = "";
        if (p !== pfad) {
            alle = [];
            waehleNichts();
            frei = 0;
            anpassung = {};
            schreibbar = false; // erst wenn der neue Ordner gelesen ist
        }
        pfad = p;
        _markiere = markiere;
        _lies();
        if (merken) {
            const r = reiter.slice(), t = r[offen];
            if (t.verlauf[t.stelle] !== p)
                r[offen] = { pfad: p, verlauf: [...t.verlauf.slice(0, t.stelle + 1), p].slice(-50), stelle: Math.min(49, t.stelle + 1) };
            reiter = r;
        }
    }
    function springe(um) {
        const r = reiter.slice(), t = r[offen], s = t.stelle + um;
        if (s < 0 || s >= t.verlauf.length)
            return;
        const von = pfad;
        r[offen] = { pfad: t.verlauf[s], verlauf: t.verlauf, stelle: s };
        reiter = r;
        _starte(t.verlauf[s], Pfad.eltern(von) === t.verlauf[s] ? Pfad.name(von) : "", false);
    }
    function hoch() {
        if (sucht)
            gehe(pfad);
        else if (archiv && pfad.endsWith("!"))
            gehe(Pfad.eltern(archivDatei), Pfad.name(archivDatei)); // aus dem Archiv heraus
        else if (!papierkorb && !sammlung && pfad !== "/")
            gehe(Pfad.eltern(pfad), Pfad.name(pfad));
    }
    function reiterAuf(p) {
        reiter = [...reiter, { pfad: p, verlauf: [], stelle: -1 }];
        offen = reiter.length - 1;
        gehe(p);
    }
    function reiterZu(i) {
        if (reiter.length < 2)
            return false;
        const war = offen;
        const r = reiter.slice();
        r.splice(i, 1);
        offen = Math.min(i < war ? war - 1 : war, r.length - 1);
        reiter = r;
        if (i === war)
            _starte(r[offen].pfad, "", false);
        return true;
    }
    function reiterWahl(i) {
        if (i === offen || !reiter[i])
            return;
        offen = i;
        _starte(reiter[i].pfad, "", false);
    }

    // --- Lesen ---
    function neuLaden() {
        if (!sucht && pfad !== "")
            _lies();
    }
    function _lies() {
        jetzt = Date.now();
        _neu = [];
        gelesen = 0;
        laedt = true;
        lesen.rufe(["orchard-dateien", "liste", "-"], Pfad.json({ pfad: pfad, versteckt: zeigeVersteckte }));
    }
    function suche() {
        if (filter.trim() === "" || papierkorb || sammlung || archiv)
            return;
        waehleNichts();
        alle = [];
        _neu = [];
        gelesen = 0;
        sucht = true;
        jetzt = Date.now();
        laedt = true;
        fehler = "";
        unvollstaendig = false;
        lesen.rufe(["orchard-dateien", "suche", "-"], Pfad.json({ pfad: pfad, text: filter, versteckt: zeigeVersteckte }));
    }
    onZeigeVersteckteChanged: neuLaden()
    onFilterChanged: {
        // Was man nicht sieht, darf nicht ausgewählt bleiben.
        waehleNichts();
        if (sucht && filter === "")
            gehe(pfad);
    }

    Ruf {
        id: lesen
        onZeile: o => {
            if (o.ordner !== undefined && !wurzel.sucht) {
                if (o.ordner !== wurzel.pfad) {
                    // Der Pfad war eine Datei oder stand anders da: Verlauf und Reiter nachziehen.
                    const r = wurzel.reiter.slice(), t = r[wurzel.offen];
                    t.verlauf[t.stelle] = o.ordner;
                    t.pfad = o.ordner;
                    wurzel.reiter = r;
                    wurzel.pfad = o.ordner;
                }
                if (o.markiere)
                    wurzel._markiere = o.markiere;
                wurzel.schreibbar = o.schreibbar === true;
                wurzel.netz = o.netz === true;
                wurzel.frei = o.frei ?? 0;
                wurzel.anpassung = o.anpassung ?? {};
            } else if (o.eintraege) {
                for (const e of o.eintraege)
                    wurzel._neu.push(e);
                wurzel.gelesen = wurzel._neu.length;
                if (wurzel.sucht)
                    wurzel.alle = wurzel._neu.slice();
            } else if (o.gelesen)
                wurzel.gelesen = o.gelesen;
            else if (o.fertig) {
                wurzel.versteckte = o.fertig.versteckt ?? 0;
                wurzel.unvollstaendig = o.fertig.unvollstaendig === true;
            }
        }
        onFertig: (code, meldung) => {
            wurzel.laedt = false;
            wurzel.fehler = code === 0 ? "" : meldung || Sprache.t("Der Ordner lässt sich nicht lesen.", "The folder cannot be read.");
            wurzel.alle = code === 0 || wurzel.sucht ? wurzel._neu : [];
            wurzel._neu = [];
            if (wurzel._markiere !== "") {
                const i = wurzel.liste.findIndex(e => e.name === wurzel._markiere);
                if (i >= 0) {
                    wurzel.waehle(i);
                    wurzel.zeige(i);
                }
                wurzel._markiere = "";
            }
            if (wurzel.stelle >= wurzel.liste.length)
                wurzel.stelle = wurzel.liste.length - 1;
            wurzel._beobachte();
        }
    }

    // --- Änderungen: der Wächter schläft, bis der Kernel etwas meldet, und läuft nur bei sichtbarem Fenster. ---
    property string _beobachtet: ""
    function _beobachte() {
        const ziel = sichtbar && !papierkorb && !sammlung && !archiv && !sucht && fehler === "" ? pfad : "";
        if (ziel === _beobachtet)
            return;
        _beobachtet = ziel;
        if (ziel === "")
            waechter.abbrechen();
        else
            waechter.rufe(["orchard-dateien", "beobachte", "-"], Pfad.json({ pfad: ziel }));
    }
    onSuchtChanged: _beobachte()
    onSichtbarChanged: {
        _beobachte();
        if (sichtbar)
            neuLaden();
    }
    Ruf {
        id: waechter
        onZeile: o => {
            if (o.geaendert && !wurzel.laedt && !wurzel.sucht)
                wurzel.neuLaden();
        }
        onFertig: wurzel._beobachtet = ""
    }

    // --- Auswahl ---
    function waehleNichts() {
        auswahl = {};
        stelle = -1;
        anker = -1;
    }
    function waehle(i, strg, umschalt) {
        if (i < 0 || i >= liste.length)
            return;
        if (umschalt && anker >= 0) {
            const a = strg ? Object.assign({}, auswahl) : {};
            for (let k = Math.min(anker, i); k <= Math.min(liste.length - 1, Math.max(anker, i)); k++)
                a[ganz(liste[k])] = true;
            auswahl = a;
        } else {
            const p = ganz(liste[i]);
            if (strg) {
                const a = Object.assign({}, auswahl);
                if (a[p])
                    delete a[p];
                else
                    a[p] = true;
                auswahl = a;
            } else
                auswahl = { [p]: true };
            anker = i;
        }
        stelle = i;
    }
    function waehleAlle() {
        const a = {};
        for (const e of liste)
            a[ganz(e)] = true;
        auswahl = a;
    }
}
