import QtQuick
import QtQuick.Dialogs
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "../dateien" as D
import "Zeilen.js" as Zeilen
import "Schreiben.js" as Schreiben
import "Editor.js" as Ed
import "Kopf.js" as Kopf

// Notizen wie ein Notizbuch: links Ordner und Schlagwörter, daneben die Liste, rechts die Notiz.
// Geschrieben wird mit echter Formatierung (Editor.qml), gespeichert bleibt reines Markdown.
// Die erste Zeile einer neuen Notiz wird ihr Name. Speichert von selbst, kurz nach dem Tippen.
FocusScope {
    id: wurzel

    property string argument: ""
    property int knopfTiefe: 0 // Platz oben links für die Fensterknöpfe (AppFenster.knoepfeTiefe)
    // Leer oder die alte Vorgabe heißt: „Notizen" im Dokumente-Ordner (bin/orchard-ordner, deutsch zuerst);
    // welcher Ordner das ist, sagt orchard-notizen beim Lesen (wurzelPfad).
    readonly property string ordner: {
        const o = String(Einstellungen.wert("notizen.ordner", "")).trim();
        if (o === "" || o === "~/Documents/Notizen")
            return "";
        return o.startsWith("~/") ? Quickshell.env("HOME") + o.slice(1) : o;
    }
    property string wurzelPfad: ordner
    readonly property string kurzPfad: wurzelPfad.replace(Quickshell.env("HOME") || "\u0000", "~")
    readonly property var angeheftet: Einstellungen.wert("notizen.angeheftet", [])
    property var alle: []
    property var ordnerListe: []
    property bool geladen: false
    property bool fehlt: false
    property string filter: "" // Unterordner
    property string schlagwort: ""
    property bool imPapierkorb: false // „Zuletzt gelöscht“: Notizen dieses Ordners im Papierkorb
    property var geloescht: []
    property string geloeschtWahl: "" // Pfad in der Tonne
    readonly property var geloeschtListe: geloescht.map(g => ({ pfad: g.tonne, titel: g.titel, anfang: g.anfang, zeit: g.zeit, offen: 0, fertig: 0, ort: g.pfad }))
    readonly property var geloeschtGewaehlt: geloescht.find(g => g.tonne === geloeschtWahl) ?? null
    onFilterChanged: imPapierkorb = false
    onSchlagwortChanged: imPapierkorb = false
    function zeigePapierkorb() {
        speichereJetzt();
        filter = "";
        schlagwort = "";
        imPapierkorb = true;
        geloeschtWahl = "";
        liesPapierkorb();
    }
    function liesPapierkorb() {
        tonne.rufe(["orchard-notizen", "geloescht", "-"], JSON.stringify({ ordner: ordner }));
    }
    function zurueckholen(t) {
        rufe.weiter = () => {
            wurzel.melde(Sprache.t("Notiz zurückgeholt", "Note restored"));
            wurzel.geloeschtWahl = "";
            wurzel.liesPapierkorb();
            wurzel.lies();
        };
        rufe.rufe(["orchard-notizen", "zurueck", "-"], JSON.stringify({ ordner: ordner, tonne: t }));
    }
    function vernichten(t) {
        const g = geloescht.find(x => x.tonne === t);
        rueckfrage.frage(Sprache.t("Endgültig löschen?", "Delete permanently?"), "„" + (g?.titel ?? "") + "“\n\n" + Sprache.t("Das lässt sich nicht rückgängig machen.", "This cannot be undone."), Sprache.t("Löschen", "Delete"), true, () => {
            rufe.weiter = () => {
                wurzel.geloeschtWahl = "";
                wurzel.liesPapierkorb();
            };
            rufe.rufe(["orchard-notizen", "vernichte", "-"], JSON.stringify({ ordner: ordner, tonne: t }));
        });
    }
    function ordnerUmbenennen(o) {
        eingabe.frage(Sprache.t("Ordner umbenennen", "Rename folder"), o.split("/").pop(), Sprache.t("Umbenennen", "Rename"), (n, gleich) => {
            if (gleich)
                return;
            rufe.weiter = r => {
                if (wurzel.filter === o)
                    wurzel.filter = r.ordner;
                // Angeheftetes zieht mit um
                Einstellungen.setze("notizen.angeheftet", wurzel.angeheftet.map(x => x.startsWith(o + "/") ? r.ordner + x.slice(o.length) : x));
                if (wurzel.offen.startsWith(o + "/")) {
                    const neu = r.ordner + wurzel.offen.slice(o.length);
                    wurzel.speichereJetzt();
                    wurzel.offen = "";
                    Qt.callLater(() => wurzel.oeffne(neu));
                }
                wurzel.lies();
            };
            sofort();
            rufe.rufe(["orchard-notizen", "ordner_benennen", "-"], JSON.stringify({ ordner: ordner, pfad: o, name: n }));
        });
    }
    function ordnerWeg(o) {
        const n = alle.filter(x => x.ordner === o || x.ordner.startsWith(o + "/")).length;
        rueckfrage.frage(Sprache.t("Ordner in den Papierkorb?", "Move folder to trash?"), "„" + o + "“" + (n > 0 ? "\n" + (n === 1 ? Sprache.t("mit 1 Notiz", "with 1 note") : Sprache.t("mit %1 Notizen", "with %1 notes").arg(n)) : ""), Sprache.t("Papierkorb", "Trash"), true, () => {
            if (wurzel.offen === o || wurzel.offen.startsWith(o + "/")) {
                sofort();
                wurzel.offen = "";
                datei.schliesse();
                editor.setze("");
            }
            rufe.weiter = () => {
                if (wurzel.filter === o || wurzel.filter.startsWith(o + "/"))
                    wurzel.filter = "";
                wurzel.lies();
            };
            rufe.rufe(["orchard-notizen", "ordner_weg", "-"], JSON.stringify({ ordner: ordner, pfad: o }));
        });
    }
    property var treffer: null // Volltextsuche: pfad → Stelle
    property string offen: "" // relativer Pfad der offenen Notiz
    property bool lesemodus: false // Strg+E: nur lesen (Verweise mit einfachem Klick)
    property bool suchtImText: false // Strg+F: Suchen und Ersetzen in der Notiz
    property var verweise: [] // Rückverweise auf die offene Notiz
    readonly property bool gliederungAn: Einstellungen.wert("notizen.gliederung", false)
    readonly property real spalteMax: ({ schmal: 640, mittel: 760, breit: 980 })[Einstellungen.wert("notizen.breite", "mittel")] ?? 760
    readonly property string anhangName: String(Einstellungen.wert("notizen.anhang", "")).trim() || Sprache.t("Anhänge", "Attachments")
    readonly property bool schreibt: offen !== "" && !lesemodus && !datei.nurLesen
    readonly property bool breit: width >= 980 // Platz für die Ordnerleiste
    property bool geaendert: false
    property string meldung: ""
    readonly property var gezeigt: {
        const f = suche.text.trim().toLowerCase();
        const l = alle.filter(n => (filter === "" || n.ordner === filter || n.ordner.startsWith(filter + "/")) && (schlagwort === "" || (n.tags ?? []).indexOf(schlagwort) >= 0) && (f === "" || n.titel.toLowerCase().includes(f) || treffer !== null && treffer[n.pfad] !== undefined));
        const nachTitel = sortierung === "titel";
        if (f !== "" && trefferReihe !== null) // Suche: Titeltreffer und häufige Treffer zuerst
            return l.map(n => Object.assign({ gruppe: "b", abschnitt: "" }, n)).sort((a, b) => (trefferReihe[a.pfad] ?? (a.titel.toLowerCase().includes(f) ? -1 : 1e9)) - (trefferReihe[b.pfad] ?? (b.titel.toLowerCase().includes(f) ? -1 : 1e9)));
        return l.map(n => Object.assign({ gruppe: angeheftet.indexOf(n.pfad) >= 0 ? "a" : "b" }, n)).sort((a, b) => a.gruppe.localeCompare(b.gruppe) || (nachTitel ? a.titel.localeCompare(b.titel, Sprache.gebiet, { numeric: true }) : b.zeit - a.zeit)).map(n => Object.assign({ abschnitt: n.gruppe === "a" ? Sprache.t("Angeheftet", "Pinned") : nachTitel ? "" : abschnittVon(n.zeit) }, n));
    }
    readonly property string sortierung: String(Einstellungen.wert("notizen.sortierung", "geaendert"))
    readonly property bool galerie: Einstellungen.wert("notizen.ansicht", "liste") === "galerie"
    property var trefferReihe: null // Volltextsuche: pfad → Rang
    readonly property string hervor: suche.text.trim()
    onHervorChanged: if (hervor === "" && !suchtImText)
        editor.suche("")
    // Ansicht und Sortierung der Liste
    function ansichtMenue(x, y) {
        const an = b => b ? "radio_button_checked" : "radio_button_unchecked";
        menue.zeige(x, y, [
            { symbol: an(!galerie), text: Sprache.t("Als Liste", "As list"), tun: () => Einstellungen.setze("notizen.ansicht", "liste") },
            { symbol: an(galerie), text: Sprache.t("Als Galerie", "As gallery"), tun: () => Einstellungen.setze("notizen.ansicht", "galerie") },
            null,
            { symbol: an(sortierung !== "titel"), text: Sprache.t("Nach Änderung sortieren", "Sort by date edited"), tun: () => Einstellungen.setze("notizen.sortierung", "geaendert") },
            { symbol: an(sortierung === "titel"), text: Sprache.t("Nach Titel sortieren", "Sort by title"), tun: () => Einstellungen.setze("notizen.sortierung", "titel") }
        ], 250);
    }
    // Wie im Notizbuch: Heute, Gestern, Vorige 7 Tage, Vorige 30 Tage, dann Monate und Jahre.
    function abschnittVon(s) {
        const d = new Date(s * 1000), jetzt = new Date();
        const heute = new Date(jetzt.getFullYear(), jetzt.getMonth(), jetzt.getDate()).getTime();
        const t = d.getTime();
        if (t >= heute)
            return Sprache.t("Heute", "Today");
        if (t >= heute - 86400000)
            return Sprache.t("Gestern", "Yesterday");
        if (t >= heute - 7 * 86400000)
            return Sprache.t("Vorige 7 Tage", "Previous 7 days");
        if (t >= heute - 30 * 86400000)
            return Sprache.t("Vorige 30 Tage", "Previous 30 days");
        if (d.getFullYear() === jetzt.getFullYear())
            return d.toLocaleDateString(Sprache.gebiet, "MMMM");
        return String(d.getFullYear());
    }
    readonly property var notiz: alle.find(n => n.pfad === offen) ?? null
    // Neue Notizen heißen, wie ihre erste Zeile – schon beim Tippen, umbenannt wird beim Verlassen.
    function titelVon(n) {
        if (n && n.pfad === offen && Schreiben.autoName(n.titel))
            return Schreiben.titelAus(editor.md) || n.titel;
        return n?.titel ?? "";
    }
    readonly property string titelText: notiz ? titelVon(notiz) : ""
    readonly property bool titelDoppelt: {
        const m = /^\s*#\s+(.+?)\s*$/m.exec(editor.md.slice(0, 400).replace(/^---\n[\s\S]*?\n---\n/, "").split("\n").find(z => z.trim() !== "") ?? "");
        return m !== null && Schreiben.titelAus(m[1]).toLowerCase() === titelText.toLowerCase();
    }
    readonly property bool titelLeer: notiz !== null && Schreiben.autoName(notiz.titel) && Schreiben.titelAus(editor.md) === ""
    readonly property string filterName: schlagwort !== "" ? "#" + schlagwort : filter !== "" ? filter.split("/").pop() : Sprache.t("Notizen", "Notes")

    // --- Aufbau wie ein Dokument-Arbeitsplatz ---
    // „baum“: links der Seitenbaum, rechts die Seite (die Liste kommt nur bei Suche, Schlagwort, „Alle Notizen“
    // und Papierkorb dazu); „spalten“: Ordner, Liste und Notiz nebeneinander wie bisher.
    readonly property string aufbau: String(Einstellungen.wert("notizen.aufbau", "baum"))
    readonly property bool baum: breit && aufbau === "baum"
    property bool listeAn: false
    readonly property bool mitListe: !baum || imPapierkorb || listeAn || schlagwort !== "" || hervor !== ""
    property string ordnerOffen: "" // Ordnerseite mit Datenbank-Ansicht statt einer Notiz
    readonly property var aufgeklappt: Einstellungen.wert("notizen.aufgeklappt", [])
    readonly property var zuletzt: Einstellungen.wert("notizen.zuletzt", [])
    readonly property var dbAnsichten: Einstellungen.wert("notizen.datenbank", ({}))
    // Deckende Flächen (kein Glas): die Seite ruhig dunkel bzw. weiß, die Leiste leicht abgesetzt
    readonly property color papierFarbe: {
        const c = Optik.dunkel ? Qt.tint(Optik.grund, Qt.rgba(1, 1, 1, 0.025)) : Qt.tint(Optik.grund, Qt.rgba(1, 1, 1, 0.92));
        return Qt.rgba(c.r, c.g, c.b, 1);
    }
    readonly property color leistenFarbe: {
        const c = Optik.dunkel ? Qt.tint(Optik.grund, Qt.rgba(1, 1, 1, 0.055)) : Qt.tint(Optik.grund, Qt.rgba(0, 0, 0, 0.025));
        return Qt.rgba(c.r, c.g, c.b, 1);
    }
    // Kopfdaten der offenen Notiz: Symbol, Titelbild, Eigenschaften
    readonly property var kopfInfo: Kopf.lies(editor.md)
    readonly property string seitenSymbol: offen !== "" ? (kopfInfo.eigen.symbol ?? "") : ""
    readonly property string titelbild: offen !== "" ? (kopfInfo.eigen.titelbild ?? "") : ""
    readonly property var eigenschaften: kopfInfo.reihe.filter(k => k !== "symbol" && k !== "titelbild")
    // Eigenschaft der offenen Notiz setzen (mit Rückgängig); „“ entfernt sie
    // Für PDF und Druck: Symbol und Seitentitel oben als Überschrift (die Seite zeigt sie außerhalb des Textes)
    function druckText() {
        const md = editor.md, ende = Kopf.lies(md).ende;
        if (titelDoppelt || titelLeer)
            return md;
        return md.slice(0, ende) + "# " + (seitenSymbol !== "" ? seitenSymbol + " " : "") + titelText + "\n\n" + md.slice(ende);
    }
    function setzeKopf(k, w, leer) {
        if (offen === "" || !schreibt || !Kopf.gueltig(k))
            return;
        editor.abgleichJetzt();
        const r = Kopf.setze(editor.md, k, w, leer === true);
        let neu = r.neu;
        if (neu !== "" && editor.md.length === r.bis)
            neu += "\n"; // hinter den (versteckten) Kopfdaten muss eine Zeile zum Schreiben bleiben
        const c = editor.cursor, d = neu.length - (r.bis - r.von);
        const z = c >= r.bis ? c + d : neu.length;
        editor.ersetze(r.von, r.bis, neu, z, z);
        // Seitenbaum, Tabelle und Board sofort mitziehen (nicht erst beim nächsten Einlesen)
        const e = Kopf.lies(editor.md).eigen, rel = offen;
        alle = alle.map(n => n.pfad === rel ? Object.assign({}, n, { symbol: String(e.symbol ?? "").slice(0, 8), eigen: e }) : n);
    }
    // Eigenschaft einer beliebigen Seite (Datenbank-Ansicht): die offene über den Editor, sonst über den Helfer
    function setzeEigenschaft(rel, k, w) {
        if (rel === offen) {
            setzeKopf(k, w);
            sofort();
            Qt.callLater(lies);
            return;
        }
        rufe.weiter = () => wurzel.lies();
        rufe.rufe(["orchard-notizen", "eigenschaft", "-"], JSON.stringify({ ordner: ordner, pfad: rel, schluessel: k, wert: w }));
    }
    function oeffneOrdner(o) {
        verlasse();
        speichereJetzt();
        ordnerOffen = o;
        listeAn = false;
        imPapierkorb = false;
        if (aufgeklappt.indexOf(o) < 0)
            Einstellungen.setze("notizen.aufgeklappt", aufgeklappt.concat([o]));
    }
    function klappe(o) {
        Einstellungen.setze("notizen.aufgeklappt", aufgeklappt.indexOf(o) >= 0 ? aufgeklappt.filter(x => x !== o) : aufgeklappt.concat([o]));
    }
    function merkeZuletzt(rel) {
        const l = [rel].concat(zuletzt.filter(x => x !== rel)).slice(0, 10);
        if (JSON.stringify(l) !== JSON.stringify(zuletzt))
            Einstellungen.setze("notizen.zuletzt", l);
    }

    focus: true
    Component.onCompleted: {
        liesWache();
        lies();
    }

    // --- Absturz-Wächter ---
    // Welche Notiz gerade offen ist, steht in einer kleinen Datei; beim sauberen Beenden wird sie geleert.
    // Steht beim Start noch eine Notiz drin und meldet orchard-app einen Absturz (oder fehlt sein Log),
    // kommt diese Notiz in die einfache Ansicht – so endet das Programm nicht jedes Mal von vorn.
    readonly property string zustandOrdner: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/orchard"
    property var schlichtListe: [] // relative Pfade, die einfach (ohne Formatierung) gezeigt werden
    property string absturzNotiz: ""
    readonly property bool offenSchlicht: offen !== "" && schlichtListe.indexOf(offen) >= 0
    function liesWache() {
        let o = {};
        try {
            o = JSON.parse(wache.text() || "{}") || {};
        } catch (e) {
            o = {};
        }
        let l = Array.isArray(o.schlicht) ? o.schlicht.filter(x => typeof x === "string" && x !== "") : [];
        const vorher = typeof o.offen === "string" ? o.offen : "";
        if (vorher !== "") {
            const log = vorlog.text();
            const abgestuerzt = log === "" || log.slice(-20000).indexOf("abgestürzt (Signal") >= 0;
            if (abgestuerzt) {
                absturzNotiz = vorher;
                if (l.indexOf(vorher) < 0)
                    l = l.concat([vorher]);
                if (argument === "")
                    argument = vorher;
            }
        }
        schlichtListe = l.slice(-100);
        wacheSchreiben("");
    }
    function wacheSchreiben(rel) {
        wache.setText(JSON.stringify({ offen: rel, schlicht: schlichtListe }) + "\n");
    }
    // Einfache Ansicht für die offene Notiz an oder aus
    function setzeSchlicht(an) {
        if (offen === "")
            return;
        sofort();
        schlichtListe = an ? schlichtListe.filter(x => x !== offen).concat([offen]) : schlichtListe.filter(x => x !== offen);
        if (!an && absturzNotiz === offen)
            absturzNotiz = "";
        const rel = offen;
        wacheSchreiben(rel);
        editor.schlicht = an;
        editor.setze(editor.md);
        geaendert = false;
    }
    // Sauberes Ende (Fenster zu, Beenden): Ausstehendes speichern, Wächter leeren
    function beenden() {
        sofort();
        wacheSchreiben("");
    }
    FileView {
        id: wache
        path: wurzel.zustandOrdner + "/notizen-wache.json"
        blockLoading: true
        blockWrites: true
        atomicWrites: true
        printErrors: false
    }
    FileView {
        id: vorlog // Log des vorigen Laufs (orchard-app legt es beim Start als .vorher.log beiseite)
        path: wurzel.zustandOrdner + "/notizen.vorher.log"
        blockLoading: true
        printErrors: false
    }
    Connections {
        target: Qt.application
        function onAboutToQuit() {
            wurzel.beenden();
        }
    }
    onOrdnerChanged: {
        schliesse();
        lies();
    }

    function ganz(rel) {
        return wurzelPfad.replace(/\/$/, "") + "/" + rel;
    }
    property real _gelesen: 0
    function lies() {
        _gelesen = Date.now();
        liste.rufe(["orchard-notizen", "liste", "-"], JSON.stringify({ ordner: ordner }));
    }
    function oeffne(rel) {
        ordnerOffen = "";
        if (rel === offen)
            return;
        verlasse();
        offen = rel;
        merkeZuletzt(rel);
        lesemodus = false;
        geaendert = false;
        verweise = [];
        const t = datei.oeffne(ganz(rel));
        // Erst festhalten, welche Notiz gleich gesetzt wird (synchron auf der Platte), dann setzen
        wacheSchreiben(rel);
        editor.schlicht = schlichtListe.indexOf(rel) >= 0;
        editor.setze(t);
        blatt.contentY = 0;
        geaendert = false;
        rueck.rufe(["orchard-notizen", "rueckverweise", "-"], JSON.stringify({ ordner: ordner, pfad: rel }));
        if (t.trim() !== "")
            fassung(rel); // Stand beim Öffnen (gleiche Stände legt der Helfer nicht doppelt ab)
        if (suchtImText)
            editor.suche(suchLeiste.frage);
        else if (hervor !== "") {
            const w = hervor.toLowerCase().split(/\s+/);
            editor.suche(t.toLowerCase().includes(hervor.toLowerCase()) ? hervor : w.find(x => t.toLowerCase().includes(x)) ?? hervor);
            if (editor.treffer.length > 0)
                Qt.callLater(() => editor.zeige(editor.flaeche.positionToRectangle(editor.treffer[0] + 1)));
        }
        if (t.trim() === "")
            Qt.callLater(() => editor.fokus());
    }
    // Vor jedem Wechsel: speichern; eine neue Notiz bekommt den Namen ihrer ersten Zeile,
    // eine leer gebliebene neue Notiz kommt in den Papierkorb.
    function verlasse() {
        if (offen === "")
            return;
        const n = notiz, t = editor.md, rel = offen;
        sofort();
        if (!n || !Schreiben.autoName(n.titel) || datei.nurLesen || geaendert)
            return;
        const name = Schreiben.titelAus(t);
        if (t.trim() === "") {
            still.warte = still.warte.concat([rel]);
            still.rufe(["orchard-notizen", "papierkorb", "-"], JSON.stringify({ ordner: ordner, pfad: rel }));
        } else if (name !== "" && name !== n.titel) {
            still.warte = still.warte.concat([rel]);
            still.rufe(["orchard-notizen", "benenne", "-"], JSON.stringify({ ordner: ordner, pfad: rel, titel: name }));
        }
    }
    function schliesse() {
        verlasse();
        offen = "";
        wacheSchreiben("");
        datei.schliesse();
        editor.setze("");
        geaendert = false;
    }
    // Ausstehendes sofort speichern (Wechsel, Schließen).
    // Beim Tippen: speichern, außer bei einem Konflikt (dann entscheidet der Banner).
    function speichereJetzt() {
        if (geaendert)
            editor.pruefeGanz();
        if (geaendert && offen !== "" && datei.speichere(editor.md, false)) {
            geaendert = false;
            merkeStand();
            // Versionsverlauf: beim Schreiben höchstens alle 5 Minuten eine Fassung
            if (Date.now() - (fassungZeit[offen] ?? 0) > 5 * 60000)
                fassung(offen);
        }
    }
    // --- Versionsverlauf: Fassungen liegen als Markdown in .verlauf/ im Notizordner ---
    property var fassungZeit: ({}) // pfad → letzte Fassung (ms)
    function fassung(rel, text) {
        if (rel === "")
            return;
        const z = Object.assign({}, fassungZeit);
        z[rel] = Date.now();
        fassungZeit = z;
        const a = { ordner: ordner, pfad: rel };
        if (text !== undefined)
            a.text = text;
        verlaufRuf.rufe(["orchard-notizen", "verlauf_sichere", "-"], JSON.stringify(a));
    }
    property var fassungen: []
    property int fassungWahl: -1
    property string fassungText: ""
    function zeigeVerlauf() {
        if (offen === "")
            return;
        sofort();
        fassung(offen); // der jetzige Stand gehört dazu
        fassungen = [];
        fassungWahl = -1;
        fassungText = "";
        verlaufBlatt.auf();
        Qt.callLater(() => verlaufListe.rufe(["orchard-notizen", "verlauf", "-"], JSON.stringify({ ordner: ordner, pfad: offen })));
    }
    function waehleFassung(i) {
        fassungWahl = i;
        fassungText = "";
        if (i >= 0 && i < fassungen.length)
            verlaufText.rufe(["orchard-notizen", "verlauf_lies", "-"], JSON.stringify({ ordner: ordner, pfad: offen, fassung: fassungen[i].fassung }));
    }
    function stelleWiederHer() {
        if (fassungText === "" && fassungWahl < 0)
            return;
        const t = fassungText;
        verlaufBlatt.zu();
        fassung(offen, editor.md); // der Stand davor bleibt im Verlauf
        editor.ersetze(0, editor.md.length, t, 0, 0); // mit Strg+Z rückgängig zu machen
        melde(Sprache.t("Fassung wiederhergestellt – Strg+Z macht es rückgängig", "Version restored – Ctrl+Z undoes it"));
    }
    // Beim Verlassen der Notiz (Wechsel, neu, umbenennen, schließen): nie etwas verwerfen.
    function sofort() {
        speichern.stop();
        if (!geaendert || offen === "")
            return;
        speichereJetzt();
        if (geaendert && (datei.konflikt || datei.nurLesen)) {
            // Wechsel, neue Notiz, Umbenennen oder Schließen mitten im Konflikt: die eigene Fassung
            // nicht verwerfen, sondern als Kopie daneben legen.
            const p = datei.sichereKopie(editor.md, Sprache.t("Konflikt", "conflict"));
            if (p !== "") {
                geaendert = false;
                melde(Sprache.t("Deine Fassung liegt als Kopie daneben", "Your version was saved as a copy next to it"));
                lies();
            }
        }
    }
    function merkeStand() {
        // Liste ohne neues Einlesen auffrischen: Zeit und Anfang der offenen Notiz
        const i = alle.findIndex(n => n.pfad === offen);
        if (i < 0)
            return;
        const l = alle.slice(), t = editor.md;
        l[i] = Object.assign({}, l[i], { zeit: Math.floor(Date.now() / 1000), anfang: Schreiben.vorschau(t, titelVon(l[i])), offen: (t.match(/^\s*[-*+]\s+\[ \]/gm) || []).length, fertig: (t.match(/^\s*[-*+]\s+\[[xX]\]/gm) || []).length });
        alle = l;
    }
    // Neue Notiz: der Cursor steht gleich im Text, die erste Zeile wird der Name (wie im Notizbuch).
    // vorlage: Name aus Editor.js (besprechung, tagebuch, aufgaben) oder leer
    function neu(vorlage, unter, schluessel, wert) {
        verlasse();
        schlagwort = "";
        const ziel = unter ?? filter;
        if (ziel !== "" && aufgeklappt.indexOf(ziel) < 0)
            Einstellungen.setze("notizen.aufgeklappt", aufgeklappt.concat([ziel]));
        rufe.weiter = o => {
            wurzel.offen = "";
            wurzel.alle = wurzel.alle.concat([{ pfad: o.pfad, titel: o.pfad.split("/").pop().replace(/\.md$/, ""), ordner: o.pfad.indexOf("/") >= 0 ? o.pfad.slice(0, o.pfad.lastIndexOf("/")) : "", anfang: "", zeit: Math.floor(Date.now() / 1000), offen: 0, fertig: 0, tags: [] }]);
            wurzel.oeffne(o.pfad);
            editor.fokus();
            if (vorlage) {
                const t = Ed.vorlage(vorlage, Sprache.deutsch, new Date());
                editor.ersetze(0, 0, t, Ed.ersteLuecke(t));
            }
            if (schluessel)
                wurzel.setzeKopf(schluessel, wert ?? "");
            lies();
        };
        rufe.rufe(["orchard-notizen", "neu", "-"], JSON.stringify({ ordner: ordner, unter: ziel }));
    }
    function umbenennen(name) {
        umbenenneDatei(offen, name);
    }
    // Tagesnotiz (Strg+T): eine Notiz je Tag im Ordner „Tagebuch“, beim ersten Öffnen mit der Vorlage
    readonly property string tagesOrdner: String(Einstellungen.wert("notizen.tagesordner", "")).trim() || Sprache.t("Tagebuch", "Journal")
    function tagesnotiz() {
        verlasse();
        const d = new Date();
        rufe.weiter = o => {
            wurzel.schlagwort = "";
            wurzel.imPapierkorb = false;
            lies();
            if (o.neu)
                wurzel.alle = wurzel.alle.concat([{ pfad: o.pfad, titel: o.pfad.split("/").pop().replace(/\.md$/, ""), ordner: o.pfad.slice(0, Math.max(0, o.pfad.lastIndexOf("/"))), anfang: "", zeit: Math.floor(Date.now() / 1000), offen: 0, fertig: 0, tags: [] }]);
            wurzel.oeffne(o.pfad);
            editor.fokus();
            const t = editor.md, h = Ed.ersteLuecke(t);
            if (o.neu && h >= 0)
                editor.flaeche.cursorPosition = h + 1;
        };
        rufe.rufe(["orchard-notizen", "tagesnotiz", "-"], JSON.stringify({ ordner: ordner, unter: tagesOrdner, titel: Qt.formatDate(d, "yyyy-MM-dd"), inhalt: Ed.vorlage("tagebuch", Sprache.deutsch, d) }));
    }
    // Fokus-Modus (Strg+Umschalt+F): nur der Text, Leiste und Liste treten zurück
    property bool fokus: false
    // Import: Markdown-/Textdateien in den gewählten Ordner holen
    function importiere(urls) {
        const l = urls.map(u => decodeURIComponent(String(u).replace(/^file:\/\//, "")));
        if (l.length === 0)
            return;
        rufe.weiter = o => {
            lies();
            const n = (o.pfade ?? []).length;
            wurzel.melde(n === 1 ? Sprache.t("1 Notiz importiert", "Imported 1 note") : Sprache.t("%1 Notizen importiert", "Imported %1 notes").arg(n));
            if (n > 0)
                Qt.callLater(() => wurzel.oeffne(o.pfade[0]));
        };
        rufe.rufe(["orchard-notizen", "importiere", "-"], JSON.stringify({ ordner: ordner, unter: filter, pfade: l, anhang: anhangName }));
    }
    function importieren() {
        importWahl.open();
    }
    function drucke() {
        if (offen === "" || pdf.laeuft)
            return;
        sofort();
        melde(Sprache.t("Wird für den Drucker vorbereitet …", "Preparing for the printer …"));
        pdf.drucken = true;
        pdf.los(druckText(), ganz(offen), titelText, "");
    }
    // Pfad in Anheften und offener Notiz nachziehen, wenn eine Datei umzieht
    function umgezogen(alt, neu) {
        if (angeheftet.indexOf(alt) >= 0)
            Einstellungen.setze("notizen.angeheftet", angeheftet.map(x => x === alt ? neu : x));
        if (offen === alt) {
            offen = "";
            lies();
            Qt.callLater(() => wurzel.oeffne(neu));
        } else
            lies();
    }
    function umbenenneDatei(rel, name) {
        const n = alle.find(x => x.pfad === rel);
        if (rel === "" || name.trim() === "" || !n || name === n.titel)
            return;
        if (rel === offen)
            sofort();
        rufe.weiter = o => {
            wurzel.umgezogen(rel, o.pfad);
            if ((o.verweise ?? 0) > 0)
                wurzel.melde(o.verweise === 1 ? Sprache.t("Verweis in 1 Notiz angepasst", "Updated links in 1 note") : Sprache.t("Verweise in %1 Notizen angepasst", "Updated links in %1 notes").arg(o.verweise));
        };
        rufe.rufe(["orchard-notizen", "benenne", "-"], JSON.stringify({ ordner: ordner, pfad: rel, titel: name, verweise: true }));
    }
    function fragUmbenennen(rel) {
        const n = alle.find(x => x.pfad === rel);
        if (n)
            eingabe.frage(Sprache.t("Notiz umbenennen", "Rename note"), titelVon(n), Sprache.t("Umbenennen", "Rename"), name => wurzel.umbenenneDatei(rel, name));
    }
    function dupliziere(rel) {
        if (rel === offen)
            sofort();
        rufe.weiter = o => {
            lies();
            Qt.callLater(() => wurzel.oeffne(o.pfad));
        };
        rufe.rufe(["orchard-notizen", "dupliziere", "-"], JSON.stringify({ ordner: ordner, pfad: rel }));
    }
    function verschiebe(rel, nach) {
        if (rel === offen)
            sofort();
        rufe.weiter = o => {
            wurzel.umgezogen(rel, o.pfad);
            wurzel.melde(Sprache.t("Verschoben nach „%1“", "Moved to “%1”").arg(nach === "" ? Sprache.t("Notizen", "Notes") : nach));
        };
        rufe.rufe(["orchard-notizen", "verschiebe", "-"], JSON.stringify({ ordner: ordner, pfad: rel, nach: nach }));
    }
    function neuerOrdner(dann, unter) {
        eingabe.frage(unter ? Sprache.t("Neuer Ordner in „%1“", "New folder in “%1”").arg(unter.split("/").pop()) : Sprache.t("Neuer Ordner", "New folder"), "", Sprache.t("Anlegen", "Create"), name => {
            rufe.weiter = o => {
                lies();
                if (dann)
                    dann(o.ordner);
                else {
                    wurzel.schlagwort = "";
                    wurzel.filter = o.ordner;
                }
            };
            rufe.rufe(["orchard-notizen", "neuer_ordner", "-"], JSON.stringify({ ordner: ordner, name: name, unter: unter ?? "" }));
        });
    }
    function kopiereText(rel) {
        if (rel === offen)
            sofort();
        Quickshell.execDetached(["sh", "-c", 'exec wl-copy --type text/plain <"$1"', "sh", ganz(rel)]);
        melde(Sprache.t("Text kopiert", "Text copied"));
    }
    // Menü „In Ordner verschieben“: an derselben Stelle wie das Menü davor
    function ordnerMenue(n, x, y) {
        const l = [{ symbol: "home", text: Sprache.t("Oberste Ebene", "Top level"), aus: n.ordner === "", tun: () => wurzel.verschiebe(n.pfad, "") }];
        for (const o of ordnerListe)
            l.push({ symbol: "folder", text: o, aus: n.ordner === o, tun: () => wurzel.verschiebe(n.pfad, o) });
        l.push(null, { symbol: "create_new_folder", text: Sprache.t("Neuer Ordner …", "New folder …"), tun: () => wurzel.neuerOrdner(o => wurzel.verschiebe(n.pfad, o)) });
        Qt.callLater(() => menue.zeige(x, y, l, 260));
    }
    function notizMenue(n, x, y) {
        menue.zeige(x, y, [
            { symbol: "push_pin", text: angeheftet.indexOf(n.pfad) >= 0 ? Sprache.t("Loslösen", "Unpin") : Sprache.t("Anheften", "Pin"), tun: () => wurzel.anheften(n.pfad) },
            { symbol: "edit", text: Sprache.t("Umbenennen …", "Rename …"), aus: datei.nurLesen && n.pfad === offen, tun: () => wurzel.fragUmbenennen(n.pfad) },
            { symbol: "content_copy", text: Sprache.t("Duplizieren", "Duplicate"), tun: () => wurzel.dupliziere(n.pfad) },
            { symbol: "drive_file_move", text: Sprache.t("In Ordner verschieben …", "Move to folder …"), tun: () => wurzel.ordnerMenue(n, x, y) },
            null,
            { symbol: "assignment", text: Sprache.t("Text kopieren", "Copy text"), tun: () => wurzel.kopiereText(n.pfad) },
            { symbol: "folder_open", text: Sprache.t("Im Dateimanager zeigen", "Show in file manager"), tun: () => Quickshell.execDetached(["orchard-app", "dateien", wurzel.ganz(n.pfad)]) },
            null,
            { symbol: "delete", text: Sprache.t("In den Papierkorb", "Move to trash"), gefahr: true, tun: () => wurzel.wegwerfen(n.pfad) }
        ], 260);
    }
    function vorlagenMenue(x, y) {
        menue.zeige(x, y, [
            { symbol: "dashboard_customize", text: Sprache.t("Vorlagen-Galerie …", "Template gallery …"), tun: () => vorlagenGalerie.auf() },
            null
        ].concat(Ed.vorlagen().map(v => ({ symbol: v.symbol, text: Sprache.deutsch ? v.de : v.en, tun: () => wurzel.neu(v.id) }))).concat([
            null,
            { symbol: "today", text: Sprache.t("Notiz für heute", "Today's note"), taste: Sprache.t("Strg+T", "Ctrl+T"), tun: () => wurzel.tagesnotiz() },
            { symbol: "upload_file", text: Sprache.t("Markdown importieren …", "Import Markdown …"), tun: () => wurzel.importieren() }
        ]), 250);
    }
    // Export: Ordner (leer = der Ordner über dem Notizordner, meist „Dokumente“)
    property string exportArt: "pdf"
    readonly property string exportOrdner: {
        const o = String(Einstellungen.wert("notizen.exportOrdner", "")).trim();
        if (o !== "")
            return o.startsWith("~/") ? Quickshell.env("HOME") + o.slice(1) : o;
        return wurzelPfad.replace(/\/[^\/]*\/?$/, "") || Quickshell.env("HOME");
    }
    function exportiere(art) {
        exportArt = art;
        exportFrage.auf();
    }
    function exportLos(ordner) {
        sofort();
        exportFrage.zu();
        if (exportArt === "pdf") {
            melde(Sprache.t("PDF wird erstellt …", "Creating PDF …"));
            pdf.drucken = false;
            pdf.los(druckText(), ganz(offen), titelText, ordner);
        } else if (exportArt === "html") {
            rufe.weiter = o => wurzel.melde(Sprache.t("Gespeichert: %1", "Saved: %1").arg(o.pfad.replace(Quickshell.env("HOME"), "~")));
            rufe.rufe(["orchard-notizen", "export_html", "-"], JSON.stringify({ notiz: ganz(offen), ziel: ordner, titel: titelText }));
        } else {
            rufe.weiter = o => wurzel.melde(Sprache.t("Gespeichert: %1", "Saved: %1").arg(o.pfad.replace(Quickshell.env("HOME"), "~")));
            rufe.rufe(["orchard-notizen", "export_md", "-"], JSON.stringify({ notiz: ganz(offen), ziel: ordner }));
        }
    }
    function folge(z) {
        if (z.startsWith("notiz:")) {
            const name = decodeURIComponent(z.slice(6)).toLowerCase();
            const n = alle.find(x => x.titel.toLowerCase() === name || x.pfad.toLowerCase() === name || x.pfad.toLowerCase() === name + ".md");
            if (n)
                oeffne(n.pfad);
            else
                melde(Sprache.t("Keine Notiz „%1“", "No note “%1”").arg(decodeURIComponent(z.slice(6))));
        } else if (z.startsWith("#")) {
            editor.springeAnker(z.slice(1)); // Inhaltsverzeichnis: zur Überschrift
        } else {
            const u = decodeURIComponent(z);
            if (/^(https?|mailto):/i.test(u))
                Qt.openUrlExternally(u);
            else if (/^file:\/\//i.test(u) || !/^[a-z][a-z0-9+.-]*:/i.test(u))
                Qt.openUrlExternally(editor.bildQuelle(z)); // Anhang neben der Notiz
        }
    }
    function anheften(rel) {
        Einstellungen.setze("notizen.angeheftet", angeheftet.indexOf(rel) >= 0 ? angeheftet.filter(x => x !== rel) : angeheftet.concat([rel]));
    }
    function wegwerfen(rel) {
        const n = alle.find(x => x.pfad === rel);
        rueckfrage.frage(Sprache.t("In den Papierkorb?", "Move to trash?"), "„" + (n?.titel ?? rel) + "“", Sprache.t("Papierkorb", "Trash"), true, () => {
            if (rel === offen) {
                sofort();
                offen = "";
                datei.schliesse();
                editor.setze("");
            }
            rufe.weiter = () => {
                Einstellungen.setze("notizen.angeheftet", angeheftet.filter(x => x !== rel));
                lies();
            };
            rufe.rufe(["orchard-notizen", "papierkorb", "-"], JSON.stringify({ ordner: ordner, pfad: rel }));
        });
    }
    // Konflikt: keine Fassung geht verloren, die jeweils andere landet als Kopie daneben.
    function behalteMeine() {
        const draussen = datei.aufPlatte();
        rufe.weiter = () => {
            if (datei.speichere(editor.md, true))
                geaendert = false;
            lies();
        };
        rufe.rufe(["orchard-notizen", "sichere", "-"], JSON.stringify({ ordner: ordner, pfad: offen, text: draussen }));
    }
    function nimmDraussen() {
        const meine = editor.md, rel = offen;
        rufe.weiter = () => {
            geaendert = false;
            offen = "";
            lies();
            Qt.callLater(() => wurzel.oeffne(rel));
        };
        rufe.rufe(["orchard-notizen", "sichere", "-"], JSON.stringify({ ordner: ordner, pfad: rel, text: meine }));
    }
    function ordnerWaehlen() {
        ordnerFrage.auf();
    }
    function melde(t) {
        meldung = t;
        weg.restart();
    }

    Timer {
        id: weg
        interval: 6000
        onTriggered: wurzel.meldung = ""
    }
    Timer {
        id: speichern
        interval: 700
        onTriggered: wurzel.speichereJetzt()
    }
    Timer {
        id: volltext
        interval: 250
        onTriggered: {
            if (suche.text.trim() === "") {
                wurzel.treffer = null;
                wurzel.trefferReihe = null;
            }
            else
                sucher.rufe(["orchard-notizen", "suche", "-"], JSON.stringify({ ordner: wurzel.ordner, text: suche.text }));
        }
    }
    Datei {
        id: datei
        onVonAussen: t => {
            if (wurzel.geaendert)
                datei.konflikt = true;
            else {
                datei.basis = datei.draussen;
                datei.konflikt = false;
                const c = editor.cursor;
                editor.setze(t);
                editor.flaeche.cursorPosition = Math.min(c, t.length) + 1;
                wurzel.geaendert = false;
            }
        }
    }
    Connections {
        target: Qt.application
        function onStateChanged() {
            // Draußen angelegte Notizen tauchen auf, ohne ständiges Nachsehen – aber nicht bei jedem
            // Fokuswechsel (unter Hyprland sehr häufig), höchstens alle 20 Sekunden.
            if (Qt.application.state === Qt.ApplicationActive) {
                if (Date.now() - wurzel._gelesen > 20000)
                    wurzel.lies();
            }
            else
                wurzel.speichereJetzt();
        }
    }
    Ruf {
        id: liste
        property var neu: []
        onZeile: o => {
            if (o.teil)
                neu = neu.concat(o.teil);
            if (o.fertig) {
                wurzel.alle = neu;
                wurzel.ordnerListe = o.ordner ?? [];
                wurzel.fehlt = o.fehlt === true;
                if (o.wurzel)
                    wurzel.wurzelPfad = o.wurzel;
                wurzel.geladen = true;
                neu = [];
                if (wurzel.argument !== "") {
                    const a = wurzel.argument;
                    wurzel.argument = "";
                    if (a === ":neu") { // Schnellnotiz (Super+Umschalt+N): leere Notiz ganz oben
                        wurzel.filter = "";
                        wurzel.neu();
                    } else if (a === ":heute")
                        wurzel.tagesnotiz();
                    else {
                        const n = wurzel.alle.find(x => wurzel.ganz(x.pfad) === a || x.pfad === a);
                        if (n)
                            wurzel.oeffne(n.pfad);
                    }
                } else if (wurzel.offen === "" && wurzel.gezeigt.length > 0 && !wurzel.schreibt)
                    wurzel.oeffne(wurzel.gezeigt[0].pfad);
            }
        }
        onFertig: (code, m) => {
            neu = [];
            if (code !== 0)
                wurzel.melde(m);
        }
    }
    Ruf {
        id: verlaufRuf
        reihe: true
    }
    Ruf {
        id: verlaufListe
        onZeile: o => {
            wurzel.fassungen = o.fassungen ?? [];
            if (wurzel.fassungen.length > 1)
                wurzel.waehleFassung(1); // die neueste ist der jetzige Stand
            else if (wurzel.fassungen.length === 1)
                wurzel.waehleFassung(0);
        }
        onFertig: (code, m) => {
            if (code !== 0)
                wurzel.melde(m);
        }
    }
    Ruf {
        id: verlaufText
        onZeile: o => wurzel.fassungText = o.text ?? ""
        onFertig: (code, m) => {
            if (code !== 0)
                wurzel.melde(m);
        }
    }
    Ruf {
        id: rueck
        onZeile: o => {
            if (o.pfad === wurzel.offen)
                wurzel.verweise = o.verweise ?? [];
        }
    }
    Ruf {
        id: tonne
        onZeile: o => {
            if (o.geloescht)
                wurzel.geloescht = o.geloescht;
        }
    }
    Ruf {
        id: sucher
        onZeile: o => {
            const t = {}, r = {};
            (o.treffer ?? []).forEach((x, i) => {
                t[x.pfad] = x.stelle;
                r[x.pfad] = i;
            });
            wurzel.trefferReihe = r;
            wurzel.treffer = t;
        }
    }
    // Stilles Umbenennen/Wegräumen neuer Notizen beim Verlassen (eigener Ruf, damit nichts durcheinanderkommt)
    Ruf {
        id: still
        reihe: true
        property var warte: []
        onZeile: o => {
            const alt = warte[0];
            warte = warte.slice(1);
            if (o.pfad && alt && wurzel.angeheftet.indexOf(alt) >= 0)
                Einstellungen.setze("notizen.angeheftet", wurzel.angeheftet.map(x => x === alt ? o.pfad : x));
            if (o.ok && alt)
                Einstellungen.setze("notizen.angeheftet", wurzel.angeheftet.filter(x => x !== alt));
        }
        onFertig: code => {
            if (code !== 0)
                warte = warte.slice(1);
            Qt.callLater(wurzel.lies);
        }
    }
    Ruf {
        id: rufe
        reihe: true
        property var weiter: null
        onZeile: o => {
            const w = weiter;
            weiter = null;
            if (w)
                w(o);
        }
        onFertig: (code, m) => {
            if (code !== 0) {
                weiter = null;
                wurzel.melde(m);
            }
        }
    }

    Keys.onPressed: e => {
        const strg = e.modifiers & Qt.ControlModifier;
        const um = e.modifiers & Qt.ShiftModifier;
        if (strg && e.key === Qt.Key_N)
            neu();
        else if (strg && um && e.key === Qt.Key_F)
            fokus = !fokus;
        else if (strg && !um && e.key === Qt.Key_T)
            tagesnotiz();
        else if (e.key === Qt.Key_Escape && fokus)
            fokus = false;
        else if (strg && e.key === Qt.Key_F && !um && offen !== "") {
            suchtImText = true;
            suchLeiste.auf(editor.hatAuswahl ? editor.md.slice(editor.auswahlVon, editor.auswahlBis) : "");
        } else if (strg && e.key === Qt.Key_F)
            suche.feld.forceActiveFocus();
        else if (strg && e.key === Qt.Key_E && offen !== "")
            lesemodus = !lesemodus;
        else if (strg && e.key === Qt.Key_S)
            speichereJetzt();
        else if (strg && e.key === Qt.Key_P && offen !== "")
            exportiere("pdf");
        else if (strg && um && e.key === Qt.Key_O && offen !== "")
            Einstellungen.setze("notizen.gliederung", !gliederungAn);
        else
            return;
        e.accepted = true;
    }

    // Hinweise über der Seite: Konflikt, einfache Ansicht
    component Hinweis: Rectangle {
        id: hw
        property string titel: ""
        property string text: ""
        property color ton: Optik.warnung
        default property alias knoepfe: hwReihe.data
        x: rechts.spalteX
        width: rechts.spalte
        height: visible ? 92 : 0
        radius: Optik.kartenRundung
        color: Qt.alpha(ton, 0.14)
        border.width: 1
        border.color: Qt.alpha(ton, 0.45)
        Schrift {
            x: 16
            y: 12
            width: parent.width - 32
            text: hw.titel
            font.weight: Font.DemiBold
        }
        Schrift {
            x: 16
            y: 32
            width: parent.width - 32
            text: hw.text
            leise: true
            groesse: Optik.klein
        }
        Row {
            id: hwReihe
            x: 12
            y: 52
            spacing: 6
        }
    }

    // Deckender Grund des ganzen Fensters: nichts scheint durch, die Seite ist ruhig dunkel (bzw. weiß)
    Rectangle {
        z: -10
        anchors.fill: parent
        color: wurzel.papierFarbe
    }

    // Menü eines Ordners (Seitenbaum, Ordnerleiste)
    function ordnerKontext(o, x, y) {
        menue.zeige(x, y, [
            { symbol: "table_chart", text: Sprache.t("Als Datenbank öffnen", "Open as database"), tun: () => wurzel.oeffneOrdner(o) },
            { symbol: "edit_square", text: Sprache.t("Neue Seite darin", "New page inside"), tun: () => wurzel.neu(undefined, o) },
            { symbol: "create_new_folder", text: Sprache.t("Neuer Unterordner …", "New subfolder …"), tun: () => wurzel.neuerOrdner(null, o) },
            { symbol: "folder_open", text: Sprache.t("Im Dateimanager zeigen", "Show in file manager"), tun: () => Quickshell.execDetached(["orchard-app", "dateien", wurzel.ganz(o)]) },
            null,
            { symbol: "edit", text: Sprache.t("Umbenennen …", "Rename …"), tun: () => wurzel.ordnerUmbenennen(o) },
            { symbol: "delete", text: Sprache.t("In den Papierkorb …", "Move to trash …"), gefahr: true, tun: () => wurzel.ordnerWeg(o) }
        ], 250);
    }
    // Ansicht einer Ordnerseite merken: { ordner: { a: Ansicht, g: Gruppe } }
    function setzeDb(o, k, w) {
        const m = Object.assign({}, dbAnsichten);
        m[o] = Object.assign({}, m[o] ?? {}, { [k]: w });
        Einstellungen.setze("notizen.datenbank", m);
    }
    // Pfad oben über der Seite: Ordner (anklickbar) › Seite
    readonly property var brotkrumen: {
        const o = ordnerOffen !== "" ? ordnerOffen : notiz ? notiz.ordner : "";
        const l = [];
        if (o !== "") {
            const t = o.split("/");
            for (let i = 0; i < t.length; i++)
                l.push({ text: t[i], ordner: t.slice(0, i + 1).join("/") });
        }
        if (ordnerOffen === "" && notiz)
            l.push({ text: (seitenSymbol !== "" ? seitenSymbol + " " : "") + titelText, ordner: null });
        return l;
    }

    // --- Links: die Seitenleiste (deckend, bündig am Rand) ---
    Rectangle {
        id: leiste
        visible: wurzel.breit && !wurzel.fokus
        x: 0
        y: 0
        width: visible ? 264 : 0
        height: parent.height
        color: wurzel.leistenFarbe
        Rectangle {
            anchors.right: parent.right
            width: 1
            height: parent.height
            color: Optik.linie
        }
        Schrift {
            id: leistenKopf
            x: 18
            y: 12 + wurzel.knopfTiefe
            height: 32
            verticalAlignment: Text.AlignVCenter
            text: Sprache.t("Notizen", "Notes")
            groesse: Optik.gross + 4
            font.weight: Font.Bold
        }
        Knopf {
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: leistenKopf.verticalCenter
            width: 32
            height: 32
            flach: true
            symbol: "edit_square"
            symbolGroesse: 18
            Accessible.name: Sprache.t("Neue Seite (Strg+N)", "New page (Ctrl+N)")
            onGedrueckt: wurzel.neu(undefined, wurzel.ordnerOffen !== "" ? wurzel.ordnerOffen : wurzel.notiz ? wurzel.notiz.ordner : "")
        }
        Item {
            id: suchPlatzLeiste
            x: 10
            anchors.top: leistenKopf.bottom
            anchors.topMargin: 10
            width: parent.width - 20
            height: wurzel.baum ? 32 : 0
        }
        Seitenbaum {
            id: baumAnsicht
            visible: wurzel.baum
            anchors {
                top: suchPlatzLeiste.bottom
                topMargin: 6
                left: parent.left
                right: parent.right
                bottom: fuss.top
                bottomMargin: 4
            }
            alle: wurzel.alle
            ordnerListe: wurzel.ordnerListe
            angeheftet: wurzel.angeheftet
            zuletzt: wurzel.zuletzt
            aufgeklappt: wurzel.aufgeklappt
            offen: wurzel.offen
            ordnerOffen: wurzel.ordnerOffen
            schlagwort: wurzel.schlagwort
            listeAn: wurzel.listeAn
            onOeffne: p => {
                wurzel.listeAn = false;
                wurzel.imPapierkorb = false;
                wurzel.schlagwort = "";
                wurzel.oeffne(p);
            }
            onOeffneOrdner: o => wurzel.oeffneOrdner(o)
            onKlappe: o => wurzel.klappe(o)
            onNeuIn: o => wurzel.neu(undefined, o)
            onNotizMenue: (n, x, y) => {
                const p = baumAnsicht.mapToItem(wurzel, x, y);
                wurzel.notizMenue(n, p.x, p.y);
            }
            onOrdnerMenue: (o, x, y) => {
                const p = baumAnsicht.mapToItem(wurzel, x, y);
                wurzel.ordnerKontext(o, p.x, p.y);
            }
            onVerschiebeNach: (pfad, o) => {
                const n = wurzel.alle.find(x => x.pfad === pfad);
                if (n && n.ordner !== o)
                    wurzel.verschiebe(pfad, o);
            }
            onWaehleSchlagwort: t => {
                wurzel.imPapierkorb = false;
                wurzel.filter = "";
                wurzel.schlagwort = t;
            }
            onAlleZeigen: {
                wurzel.imPapierkorb = false;
                wurzel.schlagwort = "";
                wurzel.filter = "";
                wurzel.listeAn = !wurzel.listeAn;
            }
            onHeute: wurzel.tagesnotiz()
            onVorlagen: (x, y) => vorlagenGalerie.auf()
        }
        Ordnerleiste {
            visible: !wurzel.baum
            anchors {
                top: leistenKopf.bottom
                topMargin: 10
                left: parent.left
                right: parent.right
                bottom: fuss.top
            }
            alle: wurzel.alle
            ordnerListe: wurzel.ordnerListe
            filter: wurzel.filter
            schlagwort: wurzel.schlagwort
            onWaehleOrdner: o => {
                wurzel.imPapierkorb = false;
                wurzel.schlagwort = "";
                wurzel.filter = o;
            }
            onWaehleSchlagwort: t => {
                wurzel.imPapierkorb = false;
                wurzel.filter = "";
                wurzel.schlagwort = t;
            }
            onNeuerOrdner: wurzel.neuerOrdner(null)
            papierkorbAn: wurzel.imPapierkorb
            onWaehlePapierkorb: wurzel.zeigePapierkorb()
            onOrdnerMenue: (o, x, y) => {
                const p = mapToItem(wurzel, x, y);
                wurzel.ordnerKontext(o, p.x, p.y);
            }
        }
        Column {
            id: fuss
            x: 6
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 10
            width: parent.width - 12
            Rectangle {
                width: parent.width
                height: 1
                color: Optik.linie
            }
            Item {
                width: 1
                height: 6
            }
            LeistenZeile {
                visible: wurzel.baum
                width: parent.width
                implicitHeight: 32
                symbol: "create_new_folder"
                text: Sprache.t("Neuer Ordner", "New folder")
                onGewaehlt: wurzel.neuerOrdner(null)
            }
            LeistenZeile {
                visible: wurzel.baum
                width: parent.width
                implicitHeight: 32
                symbol: "delete"
                text: Sprache.t("Papierkorb", "Trash")
                an: wurzel.imPapierkorb
                onGewaehlt: wurzel.zeigePapierkorb()
            }
        }
    }

    // --- Daneben: die Liste (im Seitenbaum-Aufbau nur bei Suche, Schlagwort, „Alle Notizen“, Papierkorb) ---
    // Ist das Fenster schmal, übernimmt sie die Seitenleiste (Ordner dann als Knöpfe über der Liste).
    Item {
        id: seite
        visible: !wurzel.fokus && wurzel.mitListe
        x: wurzel.breit ? leiste.x + leiste.width : 8
        y: wurzel.breit ? 0 : 8
        width: !visible ? 0 : wurzel.breit ? (wurzel.galerie && !wurzel.imPapierkorb && wurzel.width >= 1280 ? 410 : 300) : Math.max(230, Math.min(280, wurzel.width * 0.3))
        height: parent.height - (wurzel.breit ? 0 : 16)
        LeistenGrund {
            visible: !wurzel.breit
            anchors.fill: parent
            ortX: seite.x
            ortY: seite.y
            schirmB: wurzel.width
            schirmH: wurzel.height
        }
        Rectangle {
            visible: wurzel.breit
            anchors.right: parent.right
            width: 1
            height: parent.height
            color: Optik.linie
        }
        Schrift {
            id: kopf
            x: 20
            y: 16 + (wurzel.breit ? (wurzel.baum ? 30 : 0) : wurzel.knopfTiefe)
            width: parent.width - 124
            height: 28
            text: wurzel.imPapierkorb ? Sprache.t("Zuletzt gelöscht", "Recently deleted") : wurzel.hervor !== "" && wurzel.baum ? Sprache.t("Suche", "Search") : wurzel.breit ? wurzel.filterName : Sprache.t("Notizen", "Notes")
            groesse: Optik.gross + (wurzel.breit ? 3 : 7)
            font.weight: Font.Bold
        }
        Knopf {
            id: ansichtKnopf
            visible: !wurzel.imPapierkorb
            anchors.right: neuKnopf.left
            anchors.verticalCenter: kopf.verticalCenter
            flach: true
            symbol: wurzel.galerie ? "grid_view" : "view_agenda"
            symbolGroesse: 17
            Accessible.name: Sprache.t("Ansicht und Sortierung", "View and sorting")
            onGedrueckt: {
                const p = ansichtKnopf.mapToItem(wurzel, -200, ansichtKnopf.height + 4);
                wurzel.ansichtMenue(p.x, p.y);
            }
        }
        Knopf {
            id: neuKnopf
            anchors.right: vorlageKnopf.left
            anchors.verticalCenter: kopf.verticalCenter
            flach: true
            symbol: "edit_square"
            Accessible.name: Sprache.t("Neue Notiz (Strg+N)", "New note (Ctrl+N)")
            onGedrueckt: wurzel.neu()
        }
        Knopf {
            id: vorlageKnopf
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: kopf.verticalCenter
            width: 24
            flach: true
            symbol: "expand_more"
            symbolGroesse: 16
            Accessible.name: Sprache.t("Neue Notiz aus Vorlage", "New note from template")
            onGedrueckt: {
                const p = vorlageKnopf.mapToItem(wurzel, -190, vorlageKnopf.height + 4);
                wurzel.vorlagenMenue(p.x, p.y);
            }
        }
        Item {
            id: suchPlatzSeite
            x: 10
            anchors.top: kopf.bottom
            anchors.topMargin: wurzel.baum ? 0 : 12
            width: parent.width - 20
            height: wurzel.baum ? 0 : 32
        }
        Flow {
            id: ordnerWahl
            visible: !wurzel.breit && wurzel.ordnerListe.length > 0
            x: 10
            anchors.top: suchPlatzSeite.bottom
            anchors.topMargin: 8
            width: parent.width - 20
            spacing: 4
            Repeater {
                model: ordnerWahl.visible ? [""].concat(wurzel.ordnerListe.filter(o => o.indexOf("/") < 0)) : []
                Knopf {
                    required property string modelData
                    height: 28
                    flach: wurzel.filter !== modelData
                    aktiv: wurzel.filter === modelData
                    symbol: modelData === "" ? "" : "folder"
                    symbolGroesse: 15
                    text: modelData === "" ? Sprache.t("Alle", "All") : modelData
                    onGedrueckt: {
                        wurzel.schlagwort = "";
                        wurzel.filter = modelData;
                    }
                }
            }
        }
        Galerie {
            id: galerieAnsicht
            visible: wurzel.galerie && !wurzel.imPapierkorb
            anchors.fill: ansicht
            model: visible && seite.visible ? wurzel.gezeigt : []
            gewaehlt: wurzel.offen
            stellen: wurzel.treffer ?? {}
            hervor: wurzel.hervor
            wurzelPfad: wurzel.wurzelPfad
            titelVon: n => wurzel.titelVon(n)
            onOeffne: p => wurzel.oeffne(p)
            onMenue: (n, x, y) => {
                const p = galerieAnsicht.mapToItem(wurzel, x, y);
                wurzel.notizMenue(n, p.x, p.y);
            }
        }
        Liste {
            id: ansicht
            visible: !galerieAnsicht.visible
            anchors {
                top: ordnerWahl.visible ? ordnerWahl.bottom : suchPlatzSeite.bottom
                topMargin: 8
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: 6
            }
            model: !seite.visible ? [] : wurzel.imPapierkorb ? wurzel.geloeschtListe : wurzel.gezeigt
            gewaehlt: wurzel.imPapierkorb ? wurzel.geloeschtWahl : wurzel.offen
            angeheftet: wurzel.angeheftet
            stellen: wurzel.treffer ?? {}
            hervor: wurzel.imPapierkorb ? "" : wurzel.hervor
            titelVon: n => wurzel.titelVon(n)
            onOeffne: p => wurzel.imPapierkorb ? wurzel.geloeschtWahl = p : wurzel.oeffne(p)
            onMenue: (n, x, y) => {
                const p = ansicht.mapToItem(wurzel, x, y);
                if (wurzel.imPapierkorb)
                    menue.zeige(p.x, p.y, [
                        { symbol: "restore_from_trash", text: Sprache.t("Wiederherstellen", "Restore"), tun: () => wurzel.zurueckholen(n.pfad) },
                        null,
                        { symbol: "delete_forever", text: Sprache.t("Endgültig löschen", "Delete permanently"), gefahr: true, tun: () => wurzel.vernichten(n.pfad) }
                    ], 240);
                else
                    wurzel.notizMenue(n, p.x, p.y);
            }
        }
        Schrift {
            anchors.centerIn: ansicht
            visible: wurzel.imPapierkorb ? wurzel.geloescht.length === 0 : wurzel.geladen && wurzel.gezeigt.length === 0 && wurzel.alle.length > 0
            text: wurzel.imPapierkorb ? Sprache.t("Der Papierkorb ist leer", "The trash is empty") : suche.text.trim() !== "" ? Sprache.t("Nichts gefunden", "Nothing found") : Sprache.t("Hier ist noch keine Notiz", "No notes here yet")
            leise: true
        }
    }
    // Ein Suchfeld: im Seitenbaum oben in der Leiste, sonst über der Liste
    Suchfeld {
        id: suche
        parent: wurzel.baum ? suchPlatzLeiste : suchPlatzSeite
        anchors.fill: parent
        visible: parent.height > 0
        hinweis: Sprache.t("Suchen", "Search")
        onTextChanged: volltext.restart()
        Keys.onEscapePressed: text = ""
        Keys.onDownPressed: if (wurzel.gezeigt.length > 0)
            wurzel.oeffne(wurzel.gezeigt[0].pfad)
        onAngenommen: if (wurzel.gezeigt.length > 0)
            wurzel.oeffne(wurzel.gezeigt[0].pfad)
    }

    // --- Rechts: die Seite ---
    Item {
        id: rechts
        anchors {
            left: wurzel.fokus ? parent.left : seite.visible ? seite.right : leiste.right
            right: parent.right
            top: parent.top
            bottom: parent.bottom
        }
        // Gliederung daneben (die Textspalte rückt zur Seite und wird bei Bedarf schmaler, aber nie unter
        // 460 px); nur wenn auch das nicht passt, schwebt sie rechts über dem Text
        readonly property real gliederungBreite: 200
        readonly property bool gliederungDaneben: width - 96 - gliederungBreite - 24 >= 460
        readonly property bool gliederungSichtbar: wurzel.gliederungAn && wurzel.offen !== "" && wurzel.ordnerOffen === ""
        readonly property bool mitGliederung: gliederungSichtbar && gliederungDaneben
        readonly property real spalte: Math.min(width - 96 - (mitGliederung ? gliederungBreite + 24 : 0), wurzel.spalteMax)
        readonly property real spalteX: mitGliederung ? Math.max(48, (width - spalte - gliederungBreite - 24) / 2) : (width - spalte) / 2
        readonly property bool seiteOffen: wurzel.offen !== "" && wurzel.ordnerOffen === ""

        // Leer
        Leer {
            anchors.centerIn: parent
            visible: wurzel.offen === "" && wurzel.ordnerOffen === "" && wurzel.geladen
            symbol: "sticky_note_2"
            titel: wurzel.alle.length === 0 ? Sprache.t("Noch keine Notizen", "No notes yet") : Sprache.t("Wähle links eine Seite", "Pick a page on the left")
            text: Sprache.t("Jede Notiz ist eine Datei in %1", "Every note is a file in %1").arg(wurzel.kurzPfad)
            knopf: Sprache.t("Neue Seite", "New page")
            knopfSymbol: "edit_square"
            onGedrueckt: wurzel.neu()
            Knopf {
                implicitHeight: 36
                symbol: "library_add"
                text: Sprache.t("Aus Vorlage …", "From template …")
                onGedrueckt: vorlagenGalerie.auf()
            }
            Knopf {
                implicitHeight: 36
                symbol: "folder_open"
                text: Sprache.t("Ordner …", "Folder …")
                onGedrueckt: wurzel.ordnerWaehlen()
            }
        }

        // Kopfleiste: Pfad (Ordner › Seite), Zustand, Knöpfe – schmal und ruhig
        Item {
            id: notizKopf
            visible: wurzel.offen !== "" || wurzel.ordnerOffen !== ""
            x: 0
            y: 8
            width: parent.width
            height: 40
            Row {
                id: pfadReihe
                x: wurzel.fokus ? 96 : 16
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, knoepfe.x - x - 12)
                clip: true
                spacing: 0
                Repeater {
                    model: wurzel.brotkrumen
                    Row {
                        required property var modelData
                        required property int index
                        anchors.verticalCenter: parent ? parent.verticalCenter : undefined
                        Schrift {
                            visible: parent.index > 0
                            anchors.verticalCenter: parent.verticalCenter
                            text: "  /  "
                            leise: true
                            groesse: Optik.klein + 1
                        }
                        Rectangle {
                            width: krumenText.implicitWidth + 12
                            height: 26
                            radius: 6
                            color: krumenMaus.containsMouse && parent.modelData.ordner !== null ? Optik.beruehrt : "transparent"
                            Schrift {
                                id: krumenText
                                anchors.centerIn: parent
                                text: parent.parent.modelData.text
                                groesse: Optik.klein + 1
                                leise: parent.parent.modelData.ordner !== null
                                font.weight: parent.parent.modelData.ordner === null ? Font.DemiBold : Font.Normal
                            }
                            MouseArea {
                                id: krumenMaus
                                anchors.fill: parent
                                hoverEnabled: true
                                enabled: parent.parent.modelData.ordner !== null
                                cursorShape: Qt.PointingHandCursor
                                onClicked: wurzel.oeffneOrdner(parent.parent.modelData.ordner)
                            }
                        }
                    }
                }
            }
            Row {
                id: knoepfe
                visible: rechts.seiteOffen
                anchors.right: parent.right
                anchors.rightMargin: 12
                anchors.verticalCenter: parent.verticalCenter
                spacing: 2
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    rightPadding: 8
                    text: (datei.nurLesen ? Sprache.t("Nur lesen", "Read-only") : wurzel.geaendert ? Sprache.t("Wird gesichert …", "Saving …") : Sprache.t("Gesichert", "Saved")) + "  ·  " + (editor.hatAuswahl ? Sprache.t("%1 von %2 Wörtern", "%1 of %2 words").arg(editor.auswahlWoerter).arg(editor.woerter) : (editor.woerter === 1 ? Sprache.t("1 Wort", "1 word") : Sprache.t("%1 Wörter", "%1 words").arg(editor.woerter)))
                    leise: true
                    groesse: Optik.klein
                }
                Repeater {
                    model: [
                        ["toc", Sprache.t("Gliederung (Strg+Umschalt+O)", "Outline (Ctrl+Shift+O)"), () => Einstellungen.setze("notizen.gliederung", !wurzel.gliederungAn), true],
                        ["search", Sprache.t("Suchen und Ersetzen (Strg+F)", "Find and replace (Ctrl+F)"), () => {
                                wurzel.suchtImText = !wurzel.suchtImText;
                                if (wurzel.suchtImText)
                                    suchLeiste.auf("");
                            }, true]
                    ]
                    Knopf {
                        required property var modelData
                        visible: modelData[3]
                        width: 32
                        height: 32
                        flach: true
                        aktiv: (modelData[0] === "toc" && wurzel.gliederungAn) || (modelData[0] === "search" && wurzel.suchtImText)
                        symbol: modelData[0]
                        symbolGroesse: 18
                        Accessible.name: modelData[1]
                        onGedrueckt: modelData[2]()
                    }
                }
                Knopf {
                    width: 32
                    height: 32
                    flach: true
                    symbol: "star"
                    symbolGroesse: 18
                    aktiv: wurzel.angeheftet.indexOf(wurzel.offen) >= 0
                    Accessible.name: Sprache.t("Favorit", "Favourite")
                    onGedrueckt: wurzel.anheften(wurzel.offen)
                }
                Knopf {
                    id: mehr
                    width: 32
                    height: 32
                    flach: true
                    symbol: "more_horiz"
                    symbolGroesse: 18
                    Accessible.name: Sprache.t("Mehr", "More")
                    onGedrueckt: {
                        const p = mehr.mapToItem(wurzel, 0, mehr.height + 4);
                        const n = wurzel.notiz;
                        menue.zeige(p.x - 260, p.y, [
                            { symbol: wurzel.lesemodus ? "edit" : "chrome_reader_mode", text: wurzel.lesemodus ? Sprache.t("Schreiben", "Write") : Sprache.t("Nur lesen", "Read only"), taste: Sprache.t("Strg+E", "Ctrl+E"), aus: datei.nurLesen, tun: () => wurzel.lesemodus = !wurzel.lesemodus },
                            { symbol: "text_fields", text: wurzel.offenSchlicht ? Sprache.t("Mit Formatierung zeigen", "Show with formatting") : Sprache.t("Einfache Ansicht", "Plain view"), tun: () => wurzel.setzeSchlicht(!wurzel.offenSchlicht) },
                            { symbol: "content_copy", text: Sprache.t("Duplizieren", "Duplicate"), aus: !n, tun: () => wurzel.dupliziere(n.pfad) },
                            { symbol: "drive_file_move", text: Sprache.t("In Ordner verschieben …", "Move to folder …"), aus: !n, tun: () => wurzel.ordnerMenue(n, p.x - 260, p.y) },
                            { symbol: "assignment", text: Sprache.t("Text kopieren", "Copy text"), tun: () => wurzel.kopiereText(wurzel.offen) },
                            { symbol: "history", text: Sprache.t("Versionsverlauf …", "Version history …"), tun: () => wurzel.zeigeVerlauf() },
                            null,
                            { symbol: "picture_as_pdf", text: Sprache.t("Als PDF exportieren …", "Export as PDF …"), taste: Sprache.t("Strg+P", "Ctrl+P"), aus: pdf.laeuft, tun: () => wurzel.exportiere("pdf") },
                            { symbol: "download", text: Sprache.t("Als Markdown exportieren …", "Export as Markdown …"), tun: () => wurzel.exportiere("md") },
                            { symbol: "html", text: Sprache.t("Als Webseite exportieren …", "Export as web page …"), tun: () => wurzel.exportiere("html") },
                            { symbol: "print", text: Sprache.t("Drucken", "Print"), aus: pdf.laeuft, tun: () => wurzel.drucke() },
                            null,
                            { symbol: "center_focus_strong", text: wurzel.fokus ? Sprache.t("Fokus beenden", "Leave focus") : Sprache.t("Fokus-Modus", "Focus mode"), taste: Sprache.t("Strg+Umschalt+F", "Ctrl+Shift+F"), tun: () => wurzel.fokus = !wurzel.fokus },
                            null,
                            { symbol: "folder_open", text: Sprache.t("Im Dateimanager zeigen", "Show in file manager"), tun: () => Quickshell.execDetached(["orchard-app", "dateien", wurzel.ganz(wurzel.offen)]) },
                            { symbol: "drive_folder_upload", text: Sprache.t("Notizordner wählen …", "Choose notes folder …"), tun: () => wurzel.ordnerWaehlen() },
                            null,
                            { symbol: "delete", text: Sprache.t("In den Papierkorb", "Move to trash"), gefahr: true, tun: () => wurzel.wegwerfen(wurzel.offen) }
                        ], 300);
                    }
                }
            }
        }
        // Suchen und Ersetzen in der Notiz
        Suchleiste {
            id: suchLeiste
            visible: wurzel.suchtImText && rechts.seiteOffen
            x: rechts.spalteX
            anchors.top: notizKopf.bottom
            width: rechts.spalte
            height: visible ? implicitHeight : 0
            editor: editor
            schreibt: wurzel.schreibt
            onZu: {
                wurzel.suchtImText = false;
                editor.suche("");
                editor.fokus();
            }
        }
        Hinweis {
            id: konflikt
            visible: datei.konflikt && rechts.seiteOffen
            anchors.top: suchLeiste.bottom
            anchors.topMargin: visible ? 6 : 0
            titel: Sprache.t("Die Notiz wurde woanders geändert.", "The note was changed elsewhere.")
            text: Sprache.t("Nichts geht verloren: die andere Fassung kommt als Kopie daneben.", "Nothing is lost: the other version is kept as a copy next to it.")
            Knopf {
                height: 30
                aktiv: true
                text: Sprache.t("Meine behalten", "Keep mine")
                onGedrueckt: wurzel.behalteMeine()
            }
            Knopf {
                height: 30
                text: Sprache.t("Die andere laden", "Load the other")
                onGedrueckt: wurzel.nimmDraussen()
            }
        }
        Hinweis {
            id: einfachHinweis
            visible: rechts.seiteOffen && editor.einfach
            anchors.top: konflikt.bottom
            anchors.topMargin: visible ? 6 : 0
            ton: Optik.akzent
            titel: wurzel.absturzNotiz === wurzel.offen ? Sprache.t("Einfache Ansicht – Notizen wurde mit dieser Seite unerwartet beendet", "Plain view – Notes quit unexpectedly with this page open") : editor.md.length > editor.grenzeGross ? Sprache.t("Einfache Ansicht – sehr große Seite", "Plain view – very large page") : Sprache.t("Einfache Ansicht", "Plain view")
            text: Sprache.t("Der Text ist vollständig da und wird normal gespeichert, nur ohne Formatierung.", "All text is here and saves normally, just without formatting.")
            Knopf {
                height: 30
                aktiv: true
                visible: editor.md.length <= editor.grenzeGross
                text: Sprache.t("Mit Formatierung zeigen", "Show with formatting")
                onGedrueckt: wurzel.setzeSchlicht(false)
            }
        }

        Flickable {
            id: blatt
            visible: rechts.seiteOffen
            anchors {
                top: einfachHinweis.bottom
                topMargin: 4
                left: parent.left
                right: parent.right
                bottom: parent.bottom
            }
            contentHeight: seitenInhalt.height + 120
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            function zeige(r) {
                const o = papier.y;
                if (r.y + o < contentY)
                    contentY = Math.max(0, r.y + o - 20);
                else if (r.y + o + r.height > contentY + height - 30)
                    contentY = Math.min(contentHeight - height, r.y + o + r.height - height + 60);
            }
            Column {
                id: seitenInhalt
                width: blatt.width
                // Titelbild über die ganze Breite
                Item {
                    id: titelbildFlaeche
                    width: parent.width
                    height: wurzel.titelbild !== "" ? Math.round(Math.min(260, Math.max(160, blatt.height * 0.28))) : 28
                    Image {
                        id: titelbildBild
                        anchors.fill: parent
                        visible: wurzel.titelbild !== ""
                        source: wurzel.titelbild !== "" ? editor.bildQuelle(wurzel.titelbild) : ""
                        sourceSize.width: 1800
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: true
                    }
                    Rectangle {
                        anchors.fill: parent
                        visible: wurzel.titelbild !== "" && titelbildBild.status !== Image.Ready
                        color: Qt.alpha(Optik.akzent, 0.18)
                        Schrift {
                            anchors.centerIn: parent
                            visible: titelbildBild.status === Image.Error
                            text: Sprache.t("Titelbild nicht gefunden: %1", "Cover image not found: %1").arg(wurzel.titelbild)
                            leise: true
                            groesse: Optik.klein
                        }
                    }
                    HoverHandler {
                        id: titelbildMaus
                    }
                    Row {
                        visible: wurzel.titelbild !== "" && titelbildMaus.hovered && wurzel.schreibt
                        anchors.right: parent.right
                        anchors.rightMargin: rechts.width - rechts.spalteX - rechts.spalte
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: 12
                        spacing: 6
                        Knopf {
                            height: 28
                            symbol: "image"
                            symbolGroesse: 15
                            text: Sprache.t("Ändern", "Change")
                            onGedrueckt: titelbildWahl.open()
                        }
                        Knopf {
                            height: 28
                            symbol: "close"
                            symbolGroesse: 15
                            text: Sprache.t("Entfernen", "Remove")
                            onGedrueckt: wurzel.setzeKopf("titelbild", "")
                        }
                    }
                }
                // Kopf der Seite: Symbol, Knöpfe beim Überfahren, Titel, Eigenschaften
                Item {
                    id: seitenKopf
                    x: rechts.spalteX
                    width: rechts.spalte
                    height: kopfSpalte.implicitHeight + 10
                    HoverHandler {
                        id: kopfMaus
                    }
                    Column {
                        id: kopfSpalte
                        width: parent.width
                        spacing: 2
                        topPadding: wurzel.titelbild !== "" && wurzel.seitenSymbol !== "" ? 0 : 18
                        Text {
                            id: grossSymbol
                            visible: wurzel.seitenSymbol !== ""
                            text: wurzel.seitenSymbol
                            font.pixelSize: 64
                            height: visible ? 84 : 0
                            // Ein Klick wählt ein anderes
                            MouseArea {
                                anchors.fill: parent
                                enabled: wurzel.schreibt
                                cursorShape: Qt.PointingHandCursor
                                onClicked: symbolWahl.zeigeBei(grossSymbol.mapToItem(wurzel, 0, grossSymbol.height))
                            }
                        }
                        // Symbol / Titelbild / Eigenschaft hinzufügen – leise, erst beim Überfahren deutlich
                        Row {
                            id: kopfAktionen
                            height: 30
                            spacing: 2
                            visible: wurzel.schreibt
                            opacity: kopfMaus.hovered || editor.md.trim() === "" ? 1 : 0
                            Behavior on opacity {
                                NumberAnimation {
                                    duration: Bewegung.effekt
                                }
                            }
                            Knopf {
                                visible: wurzel.seitenSymbol === ""
                                height: 28
                                flach: true
                                symbol: "add_reaction"
                                symbolGroesse: 16
                                text: Sprache.t("Symbol", "Icon")
                                onGedrueckt: symbolWahl.zeigeBei(mapToItem(wurzel, 0, height + 4))
                            }
                            Knopf {
                                visible: wurzel.titelbild === ""
                                height: 28
                                flach: true
                                symbol: "image"
                                symbolGroesse: 16
                                text: Sprache.t("Titelbild", "Cover")
                                onGedrueckt: titelbildWahl.open()
                            }
                            Knopf {
                                height: 28
                                flach: true
                                symbol: "list_alt_add"
                                symbolGroesse: 16
                                text: Sprache.t("Eigenschaft", "Property")
                                onGedrueckt: wurzel.neueEigenschaftFrage(wurzel.offen)
                            }
                        }
                        TextInput {
                            id: titel
                            visible: !wurzel.titelDoppelt
                            width: parent.width
                            text: wurzel.titelText
                            color: wurzel.titelLeer && !activeFocus ? Optik.leise : Optik.text
                            selectionColor: Optik.akzent
                            selectedTextColor: Optik.aufAkzent
                            font.family: Optik.schriftKopf
                            font.pixelSize: 38
                            font.weight: Font.Bold
                            wrapMode: TextInput.Wrap
                            selectByMouse: true
                            readOnly: datei.nurLesen
                            Accessible.name: Sprache.t("Name der Notiz", "Note name")
                            onAccepted: {
                                wurzel.umbenennen(text);
                                editor.fokus();
                            }
                            onActiveFocusChanged: if (!activeFocus && text !== (wurzel.notiz?.titel ?? "") && text !== wurzel.titelText)
                                wurzel.umbenennen(text)
                            Keys.onEscapePressed: {
                                text = Qt.binding(() => wurzel.titelText);
                                editor.fokus();
                            }
                            Keys.onDownPressed: editor.fokus()
                            Schrift {
                                visible: wurzel.titelLeer && !titel.activeFocus && titel.text === ""
                                text: Sprache.t("Ohne Titel", "Untitled")
                                leise: true
                                groesse: 38
                                font.weight: Font.Bold
                            }
                        }
                        // Eigenschaften aus den Kopfdaten
                        Column {
                            width: parent.width
                            topPadding: wurzel.eigenschaften.length > 0 ? 10 : 0
                            bottomPadding: wurzel.eigenschaften.length > 0 ? 6 : 0
                            Repeater {
                                model: wurzel.eigenschaften
                                Item {
                                    id: eig
                                    required property string modelData
                                    readonly property string wert: String(wurzel.kopfInfo.eigen[modelData] ?? "")
                                    width: parent.width
                                    height: 32
                                    HoverHandler {
                                        id: eigMaus
                                    }
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: 6
                                        color: eigMaus.hovered ? Qt.alpha(Optik.text, 0.04) : "transparent"
                                    }
                                    Symbol {
                                        x: 6
                                        anchors.verticalCenter: parent.verticalCenter
                                        name: /datum|date|termin|fällig|faellig/i.test(eig.modelData) ? "calendar_today" : /status|stand/i.test(eig.modelData) ? "radio_button_checked" : /tags|schlagw/i.test(eig.modelData) ? "sell" : /url|link|adresse/i.test(eig.modelData) ? "link" : "notes"
                                        groesse: 16
                                        color: Optik.leise
                                    }
                                    Schrift {
                                        x: 30
                                        width: 150
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: eig.modelData
                                        leise: true
                                        groesse: Optik.klein + 1
                                    }
                                    TextInput {
                                        x: 190
                                        width: parent.width - 190 - 34
                                        anchors.verticalCenter: parent.verticalCenter
                                        text: eig.wert
                                        color: Optik.text
                                        selectionColor: Optik.akzent
                                        selectedTextColor: Optik.aufAkzent
                                        font.family: Optik.schrift
                                        font.pixelSize: Optik.gross
                                        clip: true
                                        selectByMouse: true
                                        readOnly: !wurzel.schreibt
                                        Accessible.name: eig.modelData
                                        onEditingFinished: if (text !== eig.wert)
                                            wurzel.setzeKopf(eig.modelData, text, true)
                                        Keys.onEscapePressed: {
                                            text = eig.wert;
                                            editor.fokus();
                                        }
                                        Schrift {
                                            visible: parent.text === "" && !parent.activeFocus
                                            text: Sprache.t("Leer", "Empty")
                                            leise: true
                                        }
                                    }
                                    Knopf {
                                        visible: eigMaus.hovered && wurzel.schreibt
                                        anchors.right: parent.right
                                        anchors.verticalCenter: parent.verticalCenter
                                        width: 26
                                        height: 26
                                        flach: true
                                        symbol: "close"
                                        symbolGroesse: 14
                                        Accessible.name: Sprache.t("Eigenschaft entfernen", "Remove property")
                                        onGedrueckt: wurzel.setzeKopf(eig.modelData, "")
                                    }
                                }
                            }
                        }
                        Rectangle {
                            visible: wurzel.eigenschaften.length > 0
                            width: parent.width
                            height: 1
                            color: Optik.linie
                        }
                    }
                }
                Column {
                    id: papier
                    x: rechts.spalteX
                    width: rechts.spalte
                    spacing: 0
                    Editor {
                        id: editor
                        width: parent.width
                        height: Math.max(implicitHeight, blatt.height - seitenKopf.height - titelbildFlaeche.height - 60 - rueckBlock.height)
                        nurLesen: wurzel.lesemodus || datei.nurLesen
                        gesperrt: datei.nurLesen
                        notizPfad: wurzel.offen !== "" ? wurzel.ganz(wurzel.offen) : ""
                        wurzelPfad: wurzel.wurzelPfad
                        anhang: wurzel.anhangName
                        titel: wurzel.alle.filter(n => n.pfad !== wurzel.offen).map(n => n.titel)
                        ueber: wurzel
                        sichtOben: blatt.contentY - papier.y - 100
                        sichtUnten: blatt.contentY - papier.y + blatt.height + 100
                        hinweis: Sprache.t("Einfach losschreiben – „/“ für Blöcke, Tabellen, Bilder, Vorlagen …", "Just start writing – “/” for blocks, tables, images, templates …")
                        onGeaendert: {
                            if (!wurzel.geaendert && md !== Zeilen.zumZeigen(datei.basis))
                                wurzel.geaendert = true;
                            if (wurzel.geaendert)
                                speichern.restart();
                        }
                        onZeige: r => blatt.zeige(r)
                        onFolge: z => wurzel.folge(z)
                        onMenue: (x, y, l) => menue.zeige(x, y, l, 250)
                        onMeldung: t => wurzel.melde(t)
                        // Klick unter den Text: ans Ende
                        MouseArea {
                            z: -1
                            anchors.left: parent.left
                            anchors.right: parent.right
                            anchors.bottom: parent.bottom
                            height: Math.max(0, parent.height - editor.flaeche.contentHeight)
                            cursorShape: Qt.IBeamCursor
                            onClicked: editor.geheZu(editor.md.length)
                        }
                    }
                    // Rückverweise: welche Notizen zeigen hierher?
                    Column {
                        id: rueckBlock
                        width: parent.width
                        visible: wurzel.verweise.length > 0
                        height: visible ? implicitHeight : 0
                        spacing: 6
                        topPadding: 18
                        Rectangle {
                            width: parent.width
                            height: 1
                            color: Optik.linie
                        }
                        Schrift {
                            topPadding: 8
                            text: Sprache.t("Verweise auf diese Seite (%1)", "Linked from (%1)").arg(wurzel.verweise.length)
                            leise: true
                            groesse: Optik.klein
                            font.weight: Font.DemiBold
                        }
                        Repeater {
                            model: wurzel.verweise
                            Rectangle {
                                required property var modelData
                                width: rueckBlock.width
                                height: 50
                                radius: 12
                                color: rueckMaus.containsMouse ? Optik.beruehrt : Qt.alpha(Optik.text, 0.04)
                                Symbol {
                                    x: 12
                                    anchors.verticalCenter: parent.verticalCenter
                                    name: "subdirectory_arrow_right"
                                    groesse: 18
                                    color: Optik.akzent
                                }
                                Schrift {
                                    x: 40
                                    y: 7
                                    width: parent.width - 52
                                    text: parent.modelData.titel
                                    font.weight: Font.DemiBold
                                }
                                Schrift {
                                    x: 40
                                    y: 26
                                    width: parent.width - 52
                                    text: parent.modelData.stelle
                                    leise: true
                                    groesse: Optik.klein
                                }
                                MouseArea {
                                    id: rueckMaus
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: wurzel.oeffne(parent.modelData.pfad)
                                }
                            }
                        }
                    }
                }
            }
        }

        // Ordnerseite: die Seiten des Ordners als Datenbank
        Datenbank {
            id: datenbank
            visible: wurzel.ordnerOffen !== ""
            x: Math.max(40, (parent.width - Math.max(rechts.spalte, Math.min(parent.width - 80, 1100))) / 2)
            width: Math.min(parent.width - 80, 1100)
            anchors.top: notizKopf.bottom
            anchors.topMargin: 24
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 16
            ordner: wurzel.ordnerOffen
            seiten: visible ? wurzel.alle.filter(n => n.ordner === wurzel.ordnerOffen) : []
            unterordner: visible ? wurzel.ordnerListe.filter(o => o.startsWith(wurzel.ordnerOffen + "/") && o.indexOf("/", wurzel.ordnerOffen.length + 1) < 0) : []
            ansicht: (wurzel.dbAnsichten[wurzel.ordnerOffen] ?? {}).a ?? "tabelle"
            gruppe: (wurzel.dbAnsichten[wurzel.ordnerOffen] ?? {}).g ?? ""
            wurzelPfad: wurzel.wurzelPfad
            onOeffne: p => wurzel.oeffne(p)
            onOeffneOrdner: o => wurzel.oeffneOrdner(o)
            onNeu: (k, w) => wurzel.neu(undefined, wurzel.ordnerOffen, k, w)
            onSetzeEigenschaft: (p, k, w) => wurzel.setzeEigenschaft(p, k, w)
            onWaehleAnsicht: a => wurzel.setzeDb(wurzel.ordnerOffen, "a", a)
            onWaehleGruppe: k => wurzel.setzeDb(wurzel.ordnerOffen, "g", k)
            onNeueEigenschaft: wurzel.neueEigenschaftFrage("")
        }

        // Gliederung: Überschriften der Notiz, Klick springt hin
        Gliederung {
            visible: rechts.gliederungSichtbar
            x: rechts.gliederungDaneben ? rechts.spalteX + rechts.spalte + 24 : rechts.width - width - 14
            y: blatt.y + 8
            width: rechts.gliederungDaneben ? rechts.gliederungBreite : 230
            height: Math.min(implicitHeight, blatt.height - 16)
            schwebt: !rechts.gliederungDaneben
            punkte: editor.gliederung
            cursor: editor.cursor
            onGehe: pos => editor.geheZu(pos)
        }
    }

    // Eigenschaft anlegen: für die offene Seite (rel = offen) oder für alle Seiten der offenen Ordnerseite (rel = "")
    function neueEigenschaftFrage(rel) {
        eingabe.frage(Sprache.t("Neue Eigenschaft", "New property"), "", Sprache.t("Anlegen", "Add"), name => {
            const k = name.trim();
            if (!Kopf.gueltig(k) || k === "symbol" || k === "titelbild") {
                wurzel.melde(Sprache.t("Name nur aus Buchstaben, Ziffern, Leerzeichen, - und _", "Use only letters, digits, spaces, - and _"));
                return;
            }
            if (rel !== "") {
                wurzel.setzeKopf(k, "", true);
                return;
            }
            for (const n of wurzel.alle.filter(x => x.ordner === wurzel.ordnerOffen))
                if (!((n.eigen ?? {})[k] !== undefined))
                    eigenRuf.rufe(["orchard-notizen", "eigenschaft", "-"], JSON.stringify({ ordner: wurzel.ordner, pfad: n.pfad, schluessel: k, wert: "", leer: true }));
        });
    }
    Ruf {
        id: eigenRuf
        reihe: true
        onFertig: (code, m) => {
            if (code !== 0)
                wurzel.melde(m);
            nachEigen.restart();
        }
    }
    Timer {
        id: nachEigen
        interval: 300
        onTriggered: wurzel.lies()
    }

    // Titelbild wählen: das Bild kommt in den Anhang-Ordner neben der Notiz
    FileDialog {
        id: titelbildWahl
        title: Sprache.t("Titelbild wählen", "Choose cover image")
        fileMode: FileDialog.OpenFile
        nameFilters: [Sprache.t("Bilder", "Images") + " (*.png *.jpg *.jpeg *.gif *.webp *.bmp *.avif)"]
        onAccepted: {
            const p = decodeURIComponent(String(selectedFile).replace(/^file:\/\//, ""));
            if (p.startsWith("/") && wurzel.offen !== "")
                titelbildRuf.rufe(["orchard-notizen", "anhang", "-"], JSON.stringify({ notiz: wurzel.ganz(wurzel.offen), pfade: [p], anhang: wurzel.anhangName }));
        }
    }
    Ruf {
        id: titelbildRuf
        onZeile: o => {
            const m = /!\[[^\]]*\]\(<?([^)<>]+?)>?\)/.exec(o.markdown ?? "");
            if (m)
                wurzel.setzeKopf("titelbild", decodeURI(m[1]));
            else if (o.meldung)
                wurzel.melde(o.meldung);
        }
        onFertig: (code, m) => {
            if (code !== 0)
                wurzel.melde(m);
        }
    }

    // Symbol der Seite wählen
    Item {
        id: symbolWahl
        anchors.fill: parent
        z: 70
        visible: false
        property point ort: Qt.point(0, 0)
        function zeigeBei(p) {
            ort = p;
            visible = true;
        }
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: symbolWahl.visible = false
            onWheel: w => w.accepted = true
        }
        Rectangle {
            x: Math.max(8, Math.min(symbolWahl.ort.x, symbolWahl.width - width - 8))
            y: Math.max(8, Math.min(symbolWahl.ort.y, symbolWahl.height - height - 8))
            width: 10 * 36 + 24
            height: symbolSpalte.implicitHeight + 24
            radius: 14
            color: Optik.dunkel ? Qt.tint(Rahmen.inhalt, Qt.rgba(1, 1, 1, 0.08)) : Rahmen.inhalt
            border.width: 1
            border.color: Optik.linie
            MouseArea {
                anchors.fill: parent
            }
            Column {
                id: symbolSpalte
                x: 12
                y: 12
                spacing: 8
                Row {
                    width: 10 * 36
                    Schrift {
                        width: parent.width - entfernen.width
                        anchors.verticalCenter: parent.verticalCenter
                        text: Sprache.t("Symbol der Seite", "Page icon")
                        leise: true
                        groesse: Optik.klein
                        font.weight: Font.DemiBold
                    }
                    Knopf {
                        id: entfernen
                        visible: wurzel.seitenSymbol !== ""
                        height: 26
                        flach: true
                        text: Sprache.t("Entfernen", "Remove")
                        onGedrueckt: {
                            symbolWahl.visible = false;
                            wurzel.setzeKopf("symbol", "");
                        }
                    }
                }
                Grid {
                    columns: 10
                    Repeater {
                        model: Kopf.symbole()
                        Rectangle {
                            required property string modelData
                            width: 36
                            height: 36
                            radius: 8
                            color: zMaus.containsMouse ? Optik.beruehrt : "transparent"
                            Text {
                                anchors.centerIn: parent
                                text: parent.modelData
                                font.pixelSize: 22
                            }
                            MouseArea {
                                id: zMaus
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    symbolWahl.visible = false;
                                    wurzel.setzeKopf("symbol", parent.modelData);
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    Vorlagen {
        id: vorlagenGalerie
        onVerwenden: id => wurzel.neu(id, wurzel.ordnerOffen !== "" ? wurzel.ordnerOffen : undefined)
        onLeer: wurzel.neu(undefined, wurzel.ordnerOffen !== "" ? wurzel.ordnerOffen : undefined)
        onVisibleChanged: if (!visible)
            wurzel.forceActiveFocus()
    }

    // Meldung unten
    Rectangle {
        visible: wurzel.meldung !== ""
        anchors.horizontalCenter: rechts.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 18
        width: Math.min(rechts.width - 40, meldungText.implicitWidth + 36)
        height: 40
        radius: 20
        color: Optik.dunkel ? Qt.tint(Rahmen.inhalt, Qt.rgba(1, 1, 1, 0.06)) : Rahmen.inhalt
        border.width: 1
        border.color: Optik.linie
        Schrift {
            id: meldungText
            anchors.centerIn: parent
            width: parent.width - 36
            horizontalAlignment: Text.AlignHCenter
            text: wurzel.meldung
        }
    }

    // Notizordner wählen
    D.Blatt {
        id: ordnerFrage
        titel: Sprache.t("Notizordner", "Notes folder")
        Schrift {
            width: parent.width
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            text: Sprache.t("Ein Ordner mit .md-Dateien, auch ein Obsidian-Ordner. Es wird nichts umgeschrieben.", "A folder with .md files, an Obsidian vault works too. Nothing gets rewritten.")
            leise: true
        }
        Ordnerwahl {
            width: parent.width
            titel: Sprache.t("Notizordner wählen", "Choose the notes folder")
            pfad: wurzel.kurzPfad
            onGewaehlt: p => {
                Einstellungen.setze("notizen.ordner", p);
                ordnerFrage.zu();
            }
        }
        Knopf {
            anchors.right: parent.right
            text: Sprache.t("Fertig", "Done")
            onGedrueckt: ordnerFrage.zu()
        }
    }
    D.Blatt {
        id: exportFrage
        titel: wurzel.exportArt === "pdf" ? Sprache.t("Als PDF exportieren", "Export as PDF") : wurzel.exportArt === "html" ? Sprache.t("Als Webseite exportieren", "Export as web page") : Sprache.t("Als Markdown exportieren", "Export as Markdown")
        Schrift {
            width: parent.width
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            text: wurzel.exportArt === "pdf" ? Sprache.t("Die Notiz kommt als A4-PDF in diesen Ordner. Nichts wird überschrieben.", "The note is saved as an A4 PDF in this folder. Nothing gets overwritten.") : wurzel.exportArt === "html" ? Sprache.t("Die Notiz kommt als eine HTML-Datei mit eingebetteten Bildern in diesen Ordner. Nichts wird überschrieben.", "The note is saved as one HTML file with embedded images in this folder. Nothing gets overwritten.") : Sprache.t("Die Datei kommt samt Bildern in diesen Ordner. Nichts wird überschrieben.", "The file and its images are copied to this folder. Nothing gets overwritten.")
            leise: true
        }
        Ordnerwahl {
            id: exportWahl
            width: parent.width
            titel: Sprache.t("Zielordner wählen", "Choose the target folder")
            pfad: wurzel.exportOrdner.replace(Quickshell.env("HOME") || "\u0000", "~")
            onGewaehlt: p => Einstellungen.setze("notizen.exportOrdner", p)
        }
        Row {
            anchors.right: parent.right
            spacing: 8
            Knopf {
                text: Sprache.t("Abbrechen", "Cancel")
                onGedrueckt: exportFrage.zu()
            }
            Knopf {
                aktiv: true
                text: Sprache.t("Exportieren", "Export")
                onGedrueckt: wurzel.exportLos(wurzel.exportOrdner)
            }
        }
    }
    PdfDruck {
        id: pdf
        onFertig: p => wurzel.melde(p === "" ? Sprache.t("An den Drucker geschickt", "Sent to the printer") : Sprache.t("PDF gespeichert: %1", "PDF saved: %1").arg(p.replace(Quickshell.env("HOME"), "~")))
        onFehler: t => wurzel.melde(t)
    }
    D.Menue {
        id: menue
    }
    // Versionsverlauf: links die Fassungen, rechts der Text der gewählten
    D.Blatt {
        id: verlaufBlatt
        titel: Sprache.t("Versionsverlauf", "Version history")
        breite: 820
        Schrift {
            width: parent.width
            wrapMode: Text.Wrap
            elide: Text.ElideNone
            leise: true
            groesse: Optik.klein
            text: Sprache.t("Beim Öffnen und alle paar Minuten beim Schreiben wird eine Fassung abgelegt (in „.verlauf“ im Notizordner). Ältere Tage behalten eine Fassung je Tag.", "A version is kept when you open a note and every few minutes while you write (in “.verlauf” in the notes folder). Older days keep one version per day.")
        }
        Item {
            width: parent.width
            height: Math.min(440, wurzel.height - 260)
            ListView {
                id: fassungsListe
                width: 230
                height: parent.height
                clip: true
                model: wurzel.fassungen
                boundsBehavior: Flickable.StopAtBounds
                delegate: Rectangle {
                    required property var modelData
                    required property int index
                    width: ListView.view.width
                    height: 52
                    radius: 8
                    color: index === wurzel.fassungWahl ? Qt.alpha(Optik.akzent, Optik.dunkel ? 0.32 : 0.22) : fMaus.containsMouse ? Optik.beruehrt : "transparent"
                    Schrift {
                        x: 10
                        y: 8
                        width: parent.width - 20
                        text: (index === 0 ? Sprache.t("Jetzt · ", "Now · ") : "") + Qt.formatDateTime(new Date(modelData.zeit * 1000), "dd.MM.yyyy  HH:mm")
                        font.weight: Font.DemiBold
                        groesse: Optik.klein + 1
                        font.features: ({ tnum: 1 })
                    }
                    Schrift {
                        x: 10
                        y: 28
                        width: parent.width - 20
                        text: modelData.anfang || Sprache.t("(leer)", "(empty)")
                        groesse: Optik.klein
                        leise: true
                    }
                    MouseArea {
                        id: fMaus
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: wurzel.waehleFassung(index)
                    }
                }
            }
            Schrift {
                visible: wurzel.fassungen.length === 0
                width: fassungsListe.width
                y: 10
                text: Sprache.t("Noch keine Fassungen", "No versions yet")
                leise: true
            }
            Rectangle {
                x: fassungsListe.width + 12
                width: parent.width - x
                height: parent.height
                radius: 8
                color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.04) : Qt.rgba(0, 0, 0, 0.03)
                border.width: 1
                border.color: Optik.linie
                Flickable {
                    id: fassungsRolle
                    anchors.fill: parent
                    anchors.margins: 14
                    clip: true
                    contentHeight: fassungsVorschau.implicitHeight
                    boundsBehavior: Flickable.StopAtBounds
                    Text {
                        id: fassungsVorschau
                        width: fassungsRolle.width
                        text: wurzel.fassungText
                        textFormat: Text.MarkdownText
                        wrapMode: Text.Wrap
                        color: Optik.text
                        font.family: Optik.schrift
                        font.pixelSize: Optik.gross
                    }
                }
            }
        }
        Row {
            anchors.right: parent.right
            spacing: 8
            Knopf {
                text: Sprache.t("Schließen", "Close")
                onGedrueckt: verlaufBlatt.zu()
            }
            Knopf {
                aktiv: true
                text: Sprache.t("Diese Fassung wiederherstellen", "Restore this version")
                enabled: wurzel.fassungWahl > 0 && wurzel.fassungText !== "" && wurzel.schreibt
                opacity: enabled ? 1 : 0.5
                onGedrueckt: wurzel.stelleWiederHer()
            }
        }
    }
    FileDialog {
        id: importWahl
        title: Sprache.t("Markdown importieren", "Import Markdown")
        fileMode: FileDialog.OpenFiles
        nameFilters: [Sprache.t("Markdown und Text (*.md *.markdown *.txt)", "Markdown and text (*.md *.markdown *.txt)")]
        onAccepted: wurzel.importiere(selectedFiles)
    }
    D.Eingabe {
        id: eingabe
    }
    Rueckfrage {
        id: rueckfrage
    }

    // „Zuletzt gelöscht“: rechts statt der Notiz ihr Anfang und was man tun kann
    Rectangle {
        visible: wurzel.imPapierkorb
        x: rechts.x
        width: rechts.width
        height: parent.height
        z: 40
        color: Rahmen.inhalt
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onWheel: w => w.accepted = true
        }
        Leer {
            anchors.centerIn: parent
            width: Math.min(parent.width - 60, 520)
            readonly property var g: wurzel.geloeschtGewaehlt
            symbol: g ? "restore_from_trash" : "delete"
            titel: g ? g.titel : Sprache.t("Zuletzt gelöscht", "Recently deleted")
            text: g ? (g.anfang || Sprache.t("Kein weiterer Text", "No additional text")) + "\n\n" + Sprache.t("Lag in: %1", "Was in: %1").arg(g.pfad.indexOf("/") >= 0 ? g.pfad.slice(0, g.pfad.lastIndexOf("/")) : Sprache.t("oberste Ebene", "top level")) + "  ·  " + Sprache.t("gelöscht %1", "deleted %1").arg(new Date(g.zeit * 1000).toLocaleString(Sprache.gebiet, Locale.ShortFormat)) : Sprache.t("Gelöschte Notizen bleiben im Papierkorb, bis er geleert wird. Wähle links eine, um sie zurückzuholen.", "Deleted notes stay in the trash until it is emptied. Pick one on the left to restore it.")
            knopf: g ? Sprache.t("Wiederherstellen", "Restore") : ""
            knopfSymbol: "restore_from_trash"
            onGedrueckt: wurzel.zurueckholen(g.tonne)
            Knopf {
                visible: parent.g !== null
                implicitHeight: 36
                symbol: "delete_forever"
                text: Sprache.t("Endgültig löschen", "Delete permanently")
                onGedrueckt: wurzel.vernichten(parent.g.tonne)
            }
        }
    }
}
