import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import "Editor.js" as E
import "Schreiben.js" as Schreiben
import "Zeilen.js" as Zeilen

// Schreibfläche mit echter Formatierung. Der reine Text des TextEdit ist (hinter einem unsichtbaren
// Kopf-Absatz) genau das Markdown; Formatierung entsteht nur über Stile, Markdown-Zeichen werden
// versteckt und erst am Cursor gezeigt. Nach jeder Änderung werden nur die betroffenen Zeilen neu
// gesetzt. Rückgängig führt ein eigener Verlauf auf dem Markdown (Strg+Z / Strg+Umschalt+Z).
Item {
    id: ed

    property bool nurLesen: false
    property bool gesperrt: false // Datei nicht beschreibbar (kein gültiges UTF-8): auch keine Kästchen
    property bool druck: false // für den PDF-Export: helles Papier, kein Cursor
    property string notizPfad: "" // voller Pfad der Datei, für Bilder und Anhänge
    property string wurzelPfad: ""
    property string anhang: "" // Ordner für Bilder neben der Notiz
    property var titel: [] // Namen aller Notizen, für [[ …
    property Item ueber: ed // Ebene für schwebende Leisten und Menüs (nicht abgeschnitten)
    property string hinweis: ""

    readonly property alias flaeche: flaeche
    property string md: ""
    property var info: E.analysiere("")
    property var anf: [0]
    property int version: 0
    readonly property int cursor: Math.max(0, flaeche.cursorPosition - 1)
    readonly property int auswahlVon: Math.max(0, flaeche.selectionStart - 1)
    readonly property int auswahlBis: Math.max(0, flaeche.selectionEnd - 1)
    readonly property bool hatAuswahl: flaeche.selectionEnd > flaeche.selectionStart
    // Gliederung und Wortzahl erst nach kurzer Ruhe (große Notizen bleiben beim Tippen flüssig)
    property int _ruhig: 0
    readonly property var gliederung: {
        _ruhig;
        return E.gliederung(md, info);
    }
    readonly property int woerter: {
        _ruhig;
        return E.woerter(md);
    }
    // Sichtbarer Bereich (px im Editor), Deko gibt es nur dort; beim Drucken überall
    property real sichtOben: 0
    property real sichtUnten: 100000
    readonly property int auswahlWoerter: hatAuswahl ? E.woerter(md.slice(auswahlVon, auswahlBis)) : 0
    property var treffer: [] // Fundstellen der Suche
    property int trefferLaenge: 0
    property int trefferJetzt: -1
    property bool notfall: false // Rich Text hat den Text verändert: schlicht weiter, nichts geht verloren

    signal geaendert
    signal folge(string ziel)
    signal zeige(rect r)
    signal menue(real x, real y, var punkte)
    signal meldung(string text)

    implicitHeight: flaeche.contentHeight + (druck ? 0 : 40)

    // --- innerer Zustand ---
    property var _gesetzt: [] // Absatzformat je Zeile, wie es im Dokument steht
    property var _verlauf: E.neuerVerlauf()
    property bool _intern: false
    property int _alt: 0 // Cursor vor der letzten Bewegung
    property int _aktivZeile: -1
    property string _aktivSchluessel: ""
    property var _bildH: ({})
    property var _deko: []
    property string _dekoText: ""
    readonly property int _von: {
        _lage;
        if (druck)
            return 0;
        const z = E.zeileVon(anf, Math.max(0, flaeche.positionAt(0, Math.max(0, sichtOben)) - 1));
        return Math.max(0, Math.floor((z - 40) / 40) * 40);
    }
    readonly property int _bis: {
        _lage;
        if (druck)
            return 1e9;
        const z = E.zeileVon(anf, Math.max(0, flaeche.positionAt(0, sichtUnten) - 1));
        return Math.ceil((z + 41) / 40) * 40;
    }
    readonly property var _dekoSicht: _deko.filter(d => d.bisZeile >= _von && d.zeile <= _bis)
    property int _lage: 0 // zählt Layout-Änderungen, damit die Deko nachrückt

    readonly property var farbwerte: ({
            text: String(druck ? "#16171a" : Optik.text),
            leise: String(druck ? Qt.rgba(0.09, 0.09, 0.1, 0.6) : Optik.leise),
            akzent: String(Optik.akzent),
            code: String(druck ? Qt.rgba(0, 0, 0, 0.06) : Optik.beruehrt),
            mark: String(Qt.alpha(Optik.akzent, 0.28)),
            fest: Optik.schriftFest,
            groesse: flaeche.font.pixelSize,
            titel: [1.9, 1.5, 1.25, 1.1, 1, 1].map(x => Math.round(flaeche.font.pixelSize * x))
        })
    onFarbwerteChanged: Qt.callLater(ed.voll, undefined)
    Component.onCompleted: voll(0)

    function _f() {
        return Object.assign({ bildH: _bildH }, farbwerte);
    }
    // Aufgedeckt wird nur beim Schreiben: mit Fokus, nicht beim Lesen oder Drucken
    function _cur() {
        return nurLesen || druck || !flaeche.activeFocus ? -1 : cursor;
    }
    function _plain() {
        return flaeche.getText(1, flaeche.length).replace(/\u2029/g, "\n");
    }
    function zeile(i) { // Text der Zeile i, ohne den ganzen Text zu zerlegen
        if (i < 0 || i >= anf.length)
            return "";
        return md.slice(anf[i], i + 1 < anf.length ? anf[i + 1] - 1 : md.length);
    }
    function _start(a, i) { // Stelle im Dokument, an der Zeile i beginnt
        return a[i] + 1;
    }

    // --- Laden ---
    function setze(text) {
        md = String(text);
        info = E.analysiere(md);
        anf = E.anfaenge(md);
        _verlauf = E.neuerVerlauf();
        notfall = false;
        _alt = 0;
        voll(0);
        _dekoNeu();
        version++;
        _ruhig++;
    }
    // Ganzes Dokument neu setzen (Laden, Farbwechsel, Notfall). c = Cursor im Markdown.
    function voll(c) {
        if (notfall) {
            _intern = true;
            flaeche.textFormat = TextEdit.PlainText;
            flaeche.text = "\n" + md;
            _intern = false;
            return;
        }
        const s = hatAuswahl ? [auswahlVon, auswahlBis] : null;
        const k = c === undefined ? cursor : c;
        _intern = true;
        flaeche.text = E.dokument(md, info, _cur() < 0 ? -1 : k, _f());
        _gesetzt = E.blockSchluessel(md, info, _f());
        _intern = false;
        _aktivZeile = E.zeileVon(anf, k);
        _aktivSchluessel = "";
        if (s)
            flaeche.select(Math.min(s[0] + 1, flaeche.length), Math.min(s[1] + 1, flaeche.length));
        else
            flaeche.cursorPosition = Math.min(md.length + 1, k + 1, flaeche.length);
        if (_plain() !== md) {
            console.warn("Notizen: Rich Text weicht vom Markdown ab, schreibe schlicht weiter");
            notfall = true;
            voll(k);
        }
        _lage++;
    }

    // Zeilen a..b des Markdowns ins Dokument setzen, dessen Zeilen a..bAlt (Stellen nach altAnf) ersetzt werden.
    function _ersetzeZeilen(a, bAlt, b, altAnf, altMd) {
        const f = _f(), k = _cur();
        const ende = altAnf[bAlt] + (bAlt + 1 < altAnf.length ? altAnf[bAlt + 1] - 1 - altAnf[bAlt] : altMd.length - altAnf[bAlt]) + 1;
        const s = _start(altAnf, a) - 1;
        // Erst ein Platzhalter ans Ende der Zeile davor: verschmilzt Qt einen leeren Absatz mit dem
        // folgenden, übernimmt er dessen Format – die Leerzeile vor einem Bild bekäme sonst den Bildplatz.
        flaeche.insert(s, "\u200b");
        flaeche.remove(s + 1, ende + 1);
        flaeche.insert(s + 1, E.stueck(md, info, anf, a, b, k, f));
        flaeche.remove(s, s + 2); // beide Platzhalter
        const neu = E.blockSchluessel(md.slice(anf[a], b + 1 < anf.length ? anf[b + 1] - 1 : md.length), info.slice(a, b + 1), f);
        const g = _gesetzt.slice();
        g.splice(a, bAlt - a + 1, ...neu);
        _gesetzt = g;
    }
    // Zeilen a..b neu setzen; das Dokument hat schon dieselben Zeilen wie md.
    // bekannt: das Absatzformat der Zeilen ist noch das gesetzte (kein Zeilenumbruch dazwischen).
    function _setzeZeilen(a, b, bekannt) {
        if (a < 0 || a >= info.length)
            return;
        b = Math.min(b, info.length - 1);
        const f = _f();
        if (bekannt && a === b) {
            const key = E.blockSchluessel(zeile(a), [info[a]], f)[0];
            if (key === _gesetzt[a] && key.indexOf("leer;") < 0) {
                const z = zeile(a);
                const s = _start(anf, a);
                flaeche.remove(s, s + z.length);
                flaeche.insert(s, E.zeileHtml(z, info[a], anf[a], _cur(), f).html);
                return;
            }
        }
        _ersetzeZeilen(a, b, b, anf, md);
    }
    // Nach jeder Änderung: welche Zeilen haben ihre Art geändert (Codezaun auf/zu …)?
    function _bisWohin(altInfo, b, delta) {
        let ende = b;
        for (let i = b + 1; i < info.length; i++) {
            const x = altInfo[i - delta];
            if (!x || JSON.stringify(x) !== JSON.stringify(info[i]))
                ende = i;
            else if (i > ende + 3 && x.art !== "code" && x.art !== "zaun")
                break;
        }
        return ende;
    }
    // Rendert, ohne Cursor und Auswahl zu verlieren
    function _behutsam(tun) {
        const sel = hatAuswahl ? [flaeche.selectionStart, flaeche.selectionEnd] : null, c = flaeche.cursorPosition;
        _intern = true;
        tun();
        _intern = false;
        if (sel)
            flaeche.select(sel[0], sel[1]);
        else
            flaeche.cursorPosition = Math.min(c, flaeche.length);
    }
    // Stimmt das Dokument noch mit dem Markdown überein? Ganz (vor dem Speichern) oder nur Zeilen a..b
    // samt Gesamtlänge (nach dem Tippen, damit große Notizen flüssig bleiben).
    function _pruefe(a, b) {
        let gut;
        if (a === undefined)
            gut = _plain() === md;
        else {
            b = Math.min(b, anf.length - 1);
            const ende = b + 1 < anf.length ? anf[b + 1] - 1 : md.length;
            gut = flaeche.length === md.length + 1 && flaeche.getText(anf[a] + 1, ende + 1).replace(/\u2029/g, "\n") === md.slice(anf[a], ende);
        }
        if (!gut) {
            console.warn("Notizen: Dokument neu gesetzt (Abgleich)");
            voll();
        }
    }
    function pruefeGanz() {
        abgleichJetzt();
        if (!notfall)
            _pruefe();
    }

    // Das TextEdit hat sich geändert (Tippen, Löschen, Enter): Markdown nachziehen, Zeilen formatieren.
    property bool _wartet: false
    function abgleich() {
        _wartet = false;
        if (_intern || notfall && flaeche.textFormat === TextEdit.PlainText && _plain() === md)
            return;
        const neu = _plain();
        if (neu === md)
            return;
        const d = E.unterschied(md, neu, Math.min(_alt, cursor));
        // Eingefügte Objekte (Bilder aus fremdem Rich Text) haben im Markdown keinen Platz
        if (d.neu.indexOf("\ufffc") >= 0) {
            md = neu.replace(/\ufffc/g, "");
            info = E.analysiere(md);
            anf = E.anfaenge(md);
            voll();
            _nachAenderung(d);
            return;
        }
        E.merke(_verlauf, d, _alt, d.pos + d.neu.length, Date.now());
        const altInfo = info, altZeilen = anf.length;
        const einzeilig = d.alt.indexOf("\n") < 0 && d.neu.indexOf("\n") < 0;
        md = neu;
        if (einzeilig) { // Zeilenanfänge dahinter rücken nur
            const z = E.zeileVon(anf, d.pos), schub = d.neu.length - d.alt.length;
            const l = anf.slice();
            for (let i = z + 1; i < l.length; i++)
                l[i] += schub;
            anf = l;
            info = E.aendereZeile(altInfo, md, anf, z) ?? E.analysiere(md);
        } else {
            info = E.analysiere(md);
            anf = E.anfaenge(md);
        }
        if (notfall) {
            _nachAenderung(d);
            return;
        }
        const a = E.zeileVon(anf, d.pos), b0 = E.zeileVon(anf, d.pos + d.neu.length);
        const b = _bisWohin(altInfo, b0, anf.length - altZeilen);
        const umbruch = d.alt.indexOf("\n") >= 0 || d.neu.indexOf("\n") >= 0;
        if (umbruch) { // Absatzformate der Zeilen im Bereich sind unbekannt
            const g = _gesetzt.slice();
            g.splice(a, (b0 - (anf.length - altZeilen)) - a + 1, ...new Array(b0 - a + 1).fill("?"));
            _gesetzt = g;
        }
        _aktivZeile = E.zeileVon(anf, cursor);
        _behutsam(() => _setzeZeilen(a, b, !umbruch));
        _pruefe(a, b);
        // Struktur gleich (gleiche Zeilen, gleiche Arten): die Deko bleibt, wie sie ist
        let gleich = !umbruch;
        for (let i = a; gleich && i <= b; i++)
            gleich = JSON.stringify(altInfo[i]) === JSON.stringify(info[i]);
        _nachAenderung(d, gleich);
    }
    function _nachAenderung(d, gleich) {
        version++;
        ruhe.restart();
        if (!gleich)
            _dekoNeu();
        else
            _lage++;
        _aktivSchluessel = E.zeileHtml(zeile(_aktivZeile), info[_aktivZeile] ?? { art: "leer" }, anf[_aktivZeile] ?? 0, _cur(), _f()).aktiv;
        _alt = cursor;
        geaendert();
        _menuePruefen(d);
    }

    // Programmatische Änderung mit Rückgängig: ersetze [von,bis) durch neu, Auswahl danach a..b
    function ersetze(von, bis, neu, a, b, ohneVerlauf) {
        if (druck)
            return;
        abgleichJetzt();
        von = Math.max(0, Math.min(von, md.length));
        bis = Math.max(von, Math.min(bis, md.length));
        const d = { pos: von, alt: md.slice(von, bis), neu: neu };
        if (d.alt === d.neu && a === undefined)
            return;
        if (!ohneVerlauf)
            E.merke(_verlauf, d, cursor, a ?? von + neu.length, Date.now(), false);
        const altMd = md, altAnf = anf, altInfo = info;
        const za = E.zeileVon(altAnf, von), zbAlt = E.zeileVon(altAnf, bis);
        md = altMd.slice(0, von) + neu + altMd.slice(bis);
        info = E.analysiere(md);
        anf = E.anfaenge(md);
        const zb = E.zeileVon(anf, von + neu.length);
        const ende = _bisWohin(altInfo, zb, anf.length - altAnf.length);
        _aktivZeile = E.zeileVon(anf, a ?? von + neu.length);
        _intern = true;
        if (notfall) {
            flaeche.remove(von + 1, bis + 1);
            flaeche.insert(von + 1, neu);
        } else {
            _ersetzeZeilen(za, zbAlt, zb, altAnf, altMd);
            if (ende > zb)
                _ersetzeZeilen(zb + 1, ende, ende, anf, md);
        }
        _intern = false;
        const x = Math.max(0, Math.min(a ?? von + neu.length, md.length)), y = Math.max(0, Math.min(b ?? x, md.length));
        if (x === y)
            flaeche.cursorPosition = x + 1;
        else
            flaeche.select(x + 1, y + 1);
        _pruefe(za, Math.max(zb, ende));
        _alt = cursor;
        version++;
        ruhe.restart();
        _dekoNeu();
        _aktivSchluessel = "";
        _aktiv();
        geaendert();
    }
    function abgleichJetzt() {
        if (_wartet)
            abgleich();
    }
    function aenderung(r) { // Ergebnis eines Befehls aus Editor.js anwenden
        if (r)
            ersetze(r.von, r.bis, r.neu, r.a, r.b);
    }
    function rueckgaengig() {
        abgleichJetzt();
        const r = E.zurueck(_verlauf);
        if (r)
            ersetze(r.von, r.bis, r.neu, r.cursor, r.cursor, true);
    }
    function wiederholen() {
        abgleichJetzt();
        const r = E.wieder(_verlauf);
        if (r)
            ersetze(r.von, r.bis, r.neu, r.cursor, r.cursor, true);
    }

    // --- Cursor: aus versteckten Vorläufen heraus, Elemente am Cursor aufdecken ---
    function _aktiv() {
        if (_intern || notfall)
            return;
        abgleichJetzt();
        const p = cursor;
        if (!hatAuswahl && flaeche.activeFocus) {
            const q = E.schnapp(md, info, anf, _alt, p);
            if (q !== p) {
                _alt = q;
                flaeche.cursorPosition = q + 1;
                return;
            }
        }
        _alt = p;
        // ohne Fokus werden die Marken auch bei bestehender Auswahl wieder versteckt
        if ((hatAuswahl && flaeche.activeFocus) || nurLesen || druck)
            return;
        const z = E.zeileVon(anf, p);
        const key = E.zeileHtml(zeile(z), info[z], anf[z], _cur(), _f()).aktiv;
        if (z === _aktivZeile && key === _aktivSchluessel)
            return;
        const alt = _aktivZeile, altKey = _aktivSchluessel;
        // Tabelle verlassen: Spalten ausrichten (ein eigener Rückgängig-Schritt)
        const istT = x => x && (x.art === "tabelle" || x.art === "trenn");
        if (alt >= 0 && alt < info.length && istT(info[alt]) && alt !== z && !flaeche.readOnly) {
            let zwischen = true;
            for (let i = Math.min(alt, z); i <= Math.max(alt, z); i++)
                zwischen = zwischen && istT(info[i]);
            if (!zwischen) {
                const r = E.ordneTabelle(md, info, alt);
                if (r) {
                    const d = r.neu.length - (r.bis - r.von);
                    _aktivZeile = -1;
                    _aktivSchluessel = "";
                    ersetze(r.von, r.bis, r.neu, p >= r.bis ? p + d : p, p >= r.bis ? p + d : p);
                    return;
                }
            }
        }
        _aktivZeile = z;
        _aktivSchluessel = key;
        _behutsam(() => {
            if (alt >= 0 && alt !== z && alt < anf.length && altKey !== "")
                _setzeZeilen(alt, alt, true);
            if (key !== "" || alt === z)
                _setzeZeilen(z, z, true);
        });
        _lage++;
    }

    // --- Deko ---
    function _dekoNeu() {
        const d = E.deko(info);
        const t = JSON.stringify(d);
        if (t !== _dekoText) {
            _dekoText = t;
            _deko = d;
        }
        _lage++;
    }
    function _rect(i, off) {
        _lage;
        flaeche.contentHeight;
        if (i < 0 || i >= anf.length)
            return Qt.rect(0, 0, 0, 0);
        return flaeche.positionToRectangle(anf[i] + 1 + (off || 0));
    }
    function bildQuelle(ziel) {
        if (/^https?:/i.test(ziel) || ziel === "")
            return "";
        let p = ziel;
        try {
            p = decodeURI(ziel);
        } catch (e) {}
        if (p.startsWith("file://"))
            return p;
        if (!p.startsWith("/"))
            p = notizPfad.slice(0, notizPfad.lastIndexOf("/")) + "/" + p;
        return "file://" + p.split("/").map(encodeURIComponent).join("/");
    }

    // --- Befehle ---
    function format(z) {
        aenderung(E.umschalte(md, auswahlVon, auswahlBis, z));
        fokus();
    }
    function verlinke() {
        aenderung(E.verlinke(md, auswahlVon, auswahlBis));
        fokus();
    }
    function art(a) {
        aenderung(E.setzeArt(md, auswahlVon, auswahlBis, a));
        fokus();
    }
    function setzeEin(text) { // an der Auswahl einfügen
        ersetze(auswahlVon, auswahlBis, text);
        fokus();
    }
    // Block in eigene Zeile setzen: ist die Zeile leer, ersetzt er sie, sonst kommt er darunter
    function block(text, cursorIn) {
        abgleichJetzt();
        const r = E.blockEinsetzen(md, anf, E.zeileVon(anf, cursor), text, cursorIn);
        ersetze(r.von, r.bis, r.neu, r.a);
        fokus();
    }
    function befehl(id) {
        const de = Sprache.deutsch;
        if (/^(absatz|titel\d|punkt|nummer|aufgabe|zitat)$/.test(id)) {
            // Aus dem Menü wird die Art gesetzt, nicht umgeschaltet
            const x = info[E.zeileVon(anf, cursor)] ?? { art: "leer" };
            const ist = x.art === "titel" ? "titel" + x.ebene : x.art;
            if (ist !== id)
                aenderung(E.setzeArt(md, cursor, cursor, id));
        } else if (id === "code")
            aenderung(E.codeblock(md, auswahlVon, auswahlBis));
        else if (id === "tabelle")
            block(E.neueTabelle(de), 2);
        else if (id === "linie")
            block("---\n", 4);
        else if (id === "bild") {
            block("![]()", 4);
            meldung(Sprache.t("Bilder auch einfach hineinziehen oder einfügen (Strg+V)", "You can also drop or paste images (Ctrl+V)"));
        } else if (id === "verweis") {
            setzeEin("[[");
            _oeffneMenue("verweis", cursor);
        } else if (id === "datum")
            setzeEin(E.datumText(new Date(), de));
        else if (id.startsWith("vorlage:")) {
            const t = E.vorlage(id.slice(8), de, new Date());
            block(t, E.ersteLuecke(t));
        }
        fokus();
    }
    function fokus() {
        flaeche.forceActiveFocus();
    }
    function geheZu(pos, bis) {
        flaeche.forceActiveFocus();
        if (bis !== undefined && bis > pos)
            flaeche.select(pos + 1, bis + 1);
        else
            flaeche.cursorPosition = Math.min(md.length, pos) + 1;
        zeige(flaeche.positionToRectangle(flaeche.cursorPosition));
    }
    function kopiere(ausschneiden) {
        if (!hatAuswahl)
            return;
        ablage.text = md.slice(auswahlVon, auswahlBis);
        ablage.selectAll();
        ablage.copy();
        ablage.text = "";
        if (ausschneiden)
            ersetze(auswahlVon, auswahlBis, "");
    }
    function einfuegen(primaer, wo) {
        if (flaeche.readOnly)
            return;
        abgleichJetzt();
        einfueger.stelle = wo !== undefined ? [wo, wo] : [auswahlVon, auswahlBis];
        einfueger.primaer = !!primaer;
        einfueger.rufe(["orchard-notizen", "einfuegen", "-"], JSON.stringify({ notiz: notizPfad, primaer: !!primaer, anhang: anhang }));
    }
    function _einfuegenSchlicht() { // Rückfall ohne wl-paste: über ein unsichtbares Textfeld
        ablage.text = "";
        ablage.paste();
        const t = Zeilen.zumZeigen(ablage.text);
        ablage.text = "";
        if (t !== "")
            ersetze(einfueger.stelle[0], einfueger.stelle[1], t);
    }
    function haken(zeile, stelle) {
        if (druck || gesperrt)
            return;
        const p = anf[zeile] + stelle;
        const an = md[p] !== " ";
        Klang.spiele(an ? "aus" : "an");
        const c = cursor;
        ersetze(p, p + 1, an ? " " : "x", c, c);
    }
    // Suche im Text
    function suche(frage) {
        treffer = E.fundstellen(md, frage);
        trefferLaenge = frage.length;
        trefferJetzt = treffer.length > 0 ? Math.max(0, treffer.findIndex(p => p >= cursor)) : -1;
    }
    function zuTreffer(i) {
        if (treffer.length === 0)
            return;
        trefferJetzt = (i + treffer.length) % treffer.length;
        geheZu(treffer[trefferJetzt], treffer[trefferJetzt] + trefferLaenge);
    }
    function ersetzeTreffer(durch) {
        if (trefferJetzt < 0 || trefferJetzt >= treffer.length)
            return;
        const p = treffer[trefferJetzt];
        ersetze(p, p + trefferLaenge, durch);
    }
    function ersetzeAlleTreffer(frage, durch) {
        const r = E.ersetzeAlle(md, frage, durch);
        if (r.anzahl > 0)
            ersetze(0, md.length, r.text, 0, 0);
        return r.anzahl;
    }

    // --- Menü für „/“ und [[ ---
    property string _menueArt: "" // "befehl" | "verweis" | ""
    property int _menueVon: -1
    property int _menueStelle: 0
    readonly property string _menueFrage: _menueArt !== "" ? md.slice(_menueVon, cursor) : ""
    readonly property var _menuePunkte: {
        if (_menueArt === "befehl")
            return E.filtere(E.befehle(), _menueFrage, Sprache.deutsch).map(b => ({ id: b.id, symbol: b.symbol, text: Sprache.deutsch ? b.de : b.en }));
        if (_menueArt === "verweis") {
            const f = _menueFrage.toLowerCase();
            return titel.filter(t => t.toLowerCase().includes(f)).slice(0, 8).map(t => ({ id: t, symbol: "description", text: t }));
        }
        return [];
    }
    function _oeffneMenue(a, von) {
        _menueArt = a;
        _menueVon = von;
        _menueStelle = 0;
    }
    function _schliesseMenue() {
        _menueArt = "";
    }
    function _menuePruefen(d) {
        const p = cursor, z = E.zeileVon(anf, p), vor = md.slice(anf[z], p);
        if (_menueArt !== "") {
            const f = _menueFrage;
            if (p < _menueVon || E.zeileVon(anf, _menueVon) !== z || f.length > 40 || /\s\s/.test(f) || (_menueArt === "verweis" && /[\]|]/.test(f)) || (_menuePunkte.length === 0 && f.length > 2 && _menueArt === "befehl"))
                _schliesseMenue();
            return;
        }
        if (d.alt === "" && d.neu === "/" && /(^|\s)\/$/.test(vor.slice(info[z]?.marke && info[z].art !== "titel" ? info[z].marke : 0)) && info[z]?.art !== "code")
            _oeffneMenue("befehl", p);
        else if (d.alt === "" && d.neu === "[" && vor.endsWith("[[") && titel.length > 0)
            _oeffneMenue("verweis", p);
    }
    function _waehle(punkt) {
        const a = _menueArt, von = _menueVon;
        _schliesseMenue();
        if (a === "befehl") {
            abgleichJetzt();
            const vorher = md, ab = _verlauf.i;
            ersetze(von - 1, cursor, "");
            befehl(punkt.id);
            E.verbinde(_verlauf, ab, vorher, md);
        } else if (a === "verweis") {
            const zu = md.slice(cursor, cursor + 2) === "]]" ? 2 : 0;
            ersetze(von, cursor + zu, punkt.id + "]]");
        }
    }

    Timer {
        id: ruhe
        interval: 400
        onTriggered: ed._ruhig++
    }
    Timer { // schwebende Formatleiste erst zeigen, wenn die Auswahl ruht
        id: leisteRuhe
        interval: 220
    }
    Connections {
        target: flaeche
        function onSelectionStartChanged() {
            leisteRuhe.restart();
        }
        function onSelectionEndChanged() {
            leisteRuhe.restart();
        }
    }

    // --- Hintergrund-Deko: Code, Tabellen, Zitate, Suchtreffer ---
    Repeater {
        model: ed._dekoSicht.filter(d => d.art === "code" || d.art === "tabelle" || d.art === "zitat")
        Rectangle {
            required property var modelData
            readonly property rect a: ed._rect(modelData.zeile)
            readonly property rect b: ed._rect(modelData.bisZeile)
            readonly property real unten: {
                ed._lage;
                return modelData.bisZeile + 1 < ed.anf.length ? ed._rect(modelData.bisZeile + 1).y - (ed.info[modelData.bisZeile + 1]?.art === "titel" ? 14 : 0) : flaeche.contentHeight;
            }
            id: grund
            // Tabelle: Rahmen von der ersten bis zur letzten Spaltenlinie der Kopfzeile
            readonly property var striche: {
                ed._lage;
                ed.version;
                return modelData.art === "tabelle" ? (modelData.rohr || []).map(k => ed._rect(modelData.zeile, k).x) : [];
            }
            readonly property real halb: modelData.art === "tabelle" ? flaeche.font.pixelSize * 0.3 : 0
            x: modelData.art === "zitat" ? 4 : modelData.art === "tabelle" && striche.length > 1 ? striche[0] + halb - 6 : 0
            y: a.y - (modelData.art === "zitat" ? 0 : 4)
            width: modelData.art === "zitat" ? 3 : modelData.art === "tabelle" && striche.length > 1 ? striche[striche.length - 1] - striche[0] + 12 : ed.width
            height: Math.max(4, (modelData.art === "zitat" ? b.y + b.height : Math.min(unten, b.y + b.height + 4)) - y)
            radius: modelData.art === "zitat" ? 1.5 : modelData.art === "tabelle" ? 8 : 10
            color: modelData.art === "zitat" ? Qt.alpha(Optik.akzent, 0.7) : modelData.art === "tabelle" ? "transparent" : ed.druck ? Qt.rgba(0, 0, 0, 0.045) : Qt.alpha(Optik.text, Optik.dunkel ? 0.06 : 0.04)
            border.width: modelData.art === "tabelle" ? 1 : 0
            border.color: ed.druck ? Qt.rgba(0, 0, 0, 0.25) : Qt.alpha(Optik.text, 0.22)
            // Kopfzeile leicht hinterlegt, Linie darunter, Spalten- und Zeilenlinien
            Rectangle {
                visible: grund.modelData.art === "tabelle" && ed.info[grund.modelData.zeile + 1]?.art === "trenn"
                x: 1
                y: 1
                width: parent.width - 2
                height: ed._rect(grund.modelData.zeile + 1).y - grund.y - 1
                radius: 7
                color: Qt.alpha(Optik.text, Optik.dunkel ? 0.07 : 0.05)
            }
            Repeater {
                model: grund.striche.slice(1, -1)
                Rectangle {
                    required property real modelData
                    x: modelData + grund.halb - grund.x
                    width: 1
                    height: grund.height
                    color: grund.border.color
                }
            }
            Repeater {
                model: grund.modelData.art === "tabelle" ? grund.modelData.bisZeile - grund.modelData.zeile : 0
                Rectangle {
                    required property int index
                    readonly property int reihe: grund.modelData.zeile + index + 1
                    visible: ed.info[reihe]?.art !== "trenn"
                    y: ed._rect(reihe).y - grund.y - (ed.info[reihe - 1]?.art === "trenn" ? 0 : 3)
                    width: grund.width
                    height: 1
                    color: grund.border.color
                }
            }
        }
    }
    Repeater {
        model: ed.treffer.length <= 500 ? ed.treffer : ed.treffer.slice(0, 500)
        Rectangle {
            required property var modelData
            required property int index
            readonly property rect a: {
                ed._lage;
                ed.version;
                return flaeche.positionToRectangle(modelData + 1);
            }
            readonly property rect b: {
                ed._lage;
                ed.version;
                return flaeche.positionToRectangle(modelData + 1 + ed.trefferLaenge);
            }
            x: a.x - 1
            y: a.y
            width: Math.max(4, (b.y === a.y ? b.x : ed.width) - a.x + 2)
            height: a.height
            radius: 4
            color: index === ed.trefferJetzt ? Qt.alpha(Optik.akzent, 0.55) : Qt.alpha(Optik.akzent, 0.22)
        }
    }

    TextEdit {
        id: flaeche
        width: parent.width
        height: Math.max(contentHeight, ed.druck ? 0 : 200)
        textFormat: TextEdit.RichText
        wrapMode: TextEdit.Wrap
        renderType: TextEdit.QtRendering
        color: ed.farbwerte.text
        selectionColor: Qt.alpha(Optik.akzent, 0.38)
        selectedTextColor: ed.farbwerte.text
        font.family: Optik.schrift
        font.pixelSize: Optik.gross + 2
        selectByMouse: !ed.druck
        persistentSelection: false
        readOnly: ed.nurLesen || ed.druck
        cursorVisible: activeFocus && !readOnly
        Accessible.name: Sprache.t("Notiz", "Note")
        cursorDelegate: Rectangle {
            width: 2
            color: Optik.akzent
            visible: flaeche.cursorVisible
        }
        onTextChanged: if (!ed._intern && !ed._wartet) {
            ed._wartet = true;
            Qt.callLater(ed.abgleich);
        }
        onCursorPositionChanged: if (!ed._intern)
            Qt.callLater(ed._aktiv)
        onActiveFocusChanged: Qt.callLater(ed._aktiv)
        onCursorRectangleChanged: if (activeFocus && !ed._intern)
            ed.zeige(cursorRectangle)
        onContentHeightChanged: ed._lage++
        onWidthChanged: ed._lage++

        Keys.onPressed: e => {
            const strg = e.modifiers & Qt.ControlModifier, um = e.modifiers & Qt.ShiftModifier, alt = e.modifiers & Qt.AltModifier;
            // Menü für „/“ und [[
            if (ed._menueArt !== "") {
                const n = ed._menuePunkte.length;
                if (e.key === Qt.Key_Escape) {
                    ed._schliesseMenue();
                    e.accepted = true;
                    return;
                }
                if (n > 0 && (e.key === Qt.Key_Down || e.key === Qt.Key_Up)) {
                    ed._menueStelle = (ed._menueStelle + (e.key === Qt.Key_Down ? 1 : -1) + n) % n;
                    e.accepted = true;
                    return;
                }
                if (n > 0 && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Tab)) {
                    ed._waehle(ed._menuePunkte[Math.min(ed._menueStelle, n - 1)]);
                    e.accepted = true;
                    return;
                }
            }
            if (e.matches(StandardKey.Undo)) {
                ed.rueckgaengig();
            } else if (e.matches(StandardKey.Redo) || strg && e.key === Qt.Key_Y) {
                ed.wiederholen();
            } else if (e.matches(StandardKey.Copy)) {
                ed.kopiere(false);
            } else if (e.matches(StandardKey.Cut)) {
                if (!readOnly)
                    ed.kopiere(true);
            } else if (e.matches(StandardKey.Paste)) {
                ed.einfuegen(false);
            } else if (e.matches(StandardKey.SelectAll)) {
                flaeche.select(1, flaeche.length);
            } else if (readOnly) {
                return;
            } else if (strg && !um && e.key === Qt.Key_B) {
                ed.format("**");
            } else if (strg && !um && e.key === Qt.Key_I) {
                ed.format("*");
            } else if (strg && um && e.key === Qt.Key_X) {
                ed.format("~~");
            } else if (strg && um && e.key === Qt.Key_H) {
                ed.format("==");
            } else if (strg && !um && e.key === Qt.Key_K) {
                ed.verlinke();
            } else if (strg && um && e.key === Qt.Key_L) {
                ed.art("aufgabe");
            } else if (strg && !um && e.key >= Qt.Key_0 && e.key <= Qt.Key_3) {
                ed.art(e.key === Qt.Key_0 ? "absatz" : "titel" + (e.key - Qt.Key_0));
            } else if (alt && (e.key === Qt.Key_Up || e.key === Qt.Key_Down)) {
                ed.abgleichJetzt();
                ed.aenderung(E.verschiebe(ed.md, ed.auswahlVon, ed.auswahlBis, e.key === Qt.Key_Down));
            } else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && !um) {
                ed.abgleichJetzt();
                const z = E.zeileVon(ed.anf, ed.cursor), s = ed.zeile(z), x = ed.info[z];
                const w = x && x.art !== "code" ? Zeilen.weiterListe(s) : null;
                if (!w || ed.hatAuswahl) {
                    e.accepted = false;
                    return;
                }
                if (w.weg > 0) { // leerer Punkt beendet die Liste; die Leerzeile trennt den folgenden Absatz
                    const liste = z > 0 && /^(punkt|nummer|aufgabe)$/.test(ed.info[z - 1]?.art ?? "") && !/^\s/.test(s);
                    ed.ersetze(ed.anf[z], ed.anf[z] + s.length, liste ? "\n" : "");
                } else {
                    ed.ersetze(ed.cursor, ed.cursor, w.neu);
                }
                // Tabelle beim Verlassen ordnen
            } else if (e.key === Qt.Key_Backspace && !ed.hatAuswahl) {
                ed.abgleichJetzt();
                const z = E.zeileVon(ed.anf, ed.cursor), x = ed.info[z];
                if (x && x.marke && x.art !== "titel" && ed.cursor === ed.anf[z] + x.marke) {
                    const s = ed.zeile(z);
                    if (/^\s/.test(s))
                        ed.aenderung(E.einruecken(ed.md, ed.cursor, ed.cursor, true));
                    else
                        ed.ersetze(ed.anf[z], ed.anf[z] + x.marke, "");
                } else {
                    e.accepted = false;
                    return;
                }
            } else if (e.key === Qt.Key_Tab || e.key === Qt.Key_Backtab) {
                ed.abgleichJetzt();
                const z = E.zeileVon(ed.anf, ed.cursor), x = ed.info[z];
                if (x && (x.art === "tabelle" || x.art === "trenn")) {
                    // Tabelle: ordnen und zur nächsten Zelle
                    const r = E.ordneTabelle(ed.md, ed.info, z);
                    if (r)
                        ed.ersetze(r.von, r.bis, r.neu, ed.cursor, ed.cursor);
                    const rest = ed.md.slice(ed.cursor);
                    const nach = e.key === Qt.Key_Backtab ? ed.md.lastIndexOf("|", ed.cursor - 2) : ed.cursor + rest.indexOf("|") + 1;
                    if (nach > 0 && nach < ed.md.length)
                        flaeche.cursorPosition = nach + 2;
                } else {
                    const r = E.einruecken(ed.md, ed.auswahlVon, ed.auswahlBis, e.key === Qt.Key_Backtab);
                    if (r)
                        ed.aenderung(r);
                    else if (e.key === Qt.Key_Tab)
                        ed.setzeEin("\t");
                }
            } else {
                return;
            }
            e.accepted = true;
        }

        // Strg+Klick (beim Lesen ein Klick) folgt einem Verweis oder einer Adresse
        TapHandler {
            acceptedModifiers: ed.nurLesen ? Qt.KeyboardModifierMask : Qt.ControlModifier
            enabled: !ed.druck
            onTapped: (ereignis, knopf) => {
                const p = flaeche.positionAt(ereignis.position.x, ereignis.position.y) - 1;
                const z = Schreiben.verweisBei(ed.md, Math.max(0, p));
                if (z !== "")
                    ed.folge(z);
            }
        }
        // Rechtsklick: Bearbeiten-Menü
        TapHandler {
            acceptedButtons: Qt.RightButton
            enabled: !ed.druck
            onTapped: (ereignis, knopf) => {
                const p = flaeche.mapToItem(ed.ueber, ereignis.position.x, ereignis.position.y);
                const schreib = !flaeche.readOnly;
                ed.menue(p.x, p.y, [
                    { symbol: "content_cut", text: Sprache.t("Ausschneiden", "Cut"), taste: "Strg+X", aus: !ed.hatAuswahl || !schreib, tun: () => ed.kopiere(true) },
                    { symbol: "content_copy", text: Sprache.t("Kopieren", "Copy"), taste: "Strg+C", aus: !ed.hatAuswahl, tun: () => ed.kopiere(false) },
                    { symbol: "content_paste", text: Sprache.t("Einfügen", "Paste"), taste: "Strg+V", aus: !schreib, tun: () => ed.einfuegen(false) },
                    null,
                    { symbol: "format_bold", text: Sprache.t("Fett", "Bold"), taste: "Strg+B", aus: !schreib, tun: () => ed.format("**") },
                    { symbol: "format_italic", text: Sprache.t("Kursiv", "Italic"), taste: "Strg+I", aus: !schreib, tun: () => ed.format("*") },
                    { symbol: "link", text: Sprache.t("Link", "Link"), taste: "Strg+K", aus: !schreib, tun: () => ed.verlinke() },
                    null,
                    { symbol: "select_all", text: Sprache.t("Alles auswählen", "Select all"), taste: "Strg+A", tun: () => flaeche.select(1, flaeche.length) }
                ]);
            }
        }
        // Mittelklick fügt die Auswahl ein (als reiner Text, wie überall unter Linux)
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.MiddleButton
            enabled: !flaeche.readOnly
            onClicked: m => {
                const p = flaeche.positionAt(m.x, m.y);
                flaeche.cursorPosition = p;
                ed.einfuegen(true, Math.max(0, p - 1));
            }
        }
        Schrift {
            visible: ed.md === "" && !ed.druck
            y: 1
            text: ed.hinweis
            leise: true
            groesse: flaeche.font.pixelSize
        }
    }

    // --- Vordergrund-Deko: Punkte, Nummern, Kästchen, Linien, Bilder ---
    Repeater {
        model: ed._dekoSicht.filter(d => d.art !== "code" && d.art !== "tabelle" && d.art !== "zitat")
        Item {
            id: dk
            required property var modelData
            readonly property rect r: ed._rect(modelData.zeile, modelData.marke)
            readonly property real links: modelData.art === "linie" || modelData.art === "bild" ? 0 : 28 * modelData.ebene
            x: links
            y: r.y
            width: modelData.art === "linie" || modelData.art === "bild" ? ed.width : 28
            height: modelData.art === "bild" ? (ed._bildH[modelData.ziel] ?? 200) + r.height + 12 : r.height
            // Punkt
            Rectangle {
                visible: dk.modelData.art === "punkt"
                x: 12
                anchors.verticalCenter: parent.verticalCenter
                width: [6, 6, 5][Math.min(2, dk.modelData.ebene)]
                height: width
                radius: width / 2
                color: dk.modelData.ebene % 2 === 1 ? "transparent" : ed.druck ? ed.farbwerte.text : Optik.akzent
                border.width: dk.modelData.ebene % 2 === 1 ? 1.5 : 0
                border.color: ed.druck ? ed.farbwerte.text : Optik.akzent
            }
            // Nummer
            Text {
                visible: dk.modelData.art === "nummer"
                anchors.right: parent.right
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                text: dk.modelData.text
                color: ed.druck ? ed.farbwerte.text : Optik.akzent
                font.family: Optik.schrift
                font.pixelSize: flaeche.font.pixelSize
                font.features: { "tnum": 1 }
            }
            // Kästchen
            Rectangle {
                visible: dk.modelData.art === "aufgabe"
                x: 5
                anchors.verticalCenter: parent.verticalCenter
                width: 18
                height: 18
                radius: 9
                color: dk.modelData.an ? (ed.druck ? ed.farbwerte.text : Optik.akzent) : "transparent"
                border.width: dk.modelData.an ? 0 : 1.6
                border.color: kastenMaus.containsMouse ? Optik.akzent : ed.druck ? ed.farbwerte.text : Optik.leise
                Symbol {
                    anchors.centerIn: parent
                    visible: dk.modelData.an
                    name: "check"
                    groesse: 14
                    color: ed.druck ? "white" : Optik.aufAkzent
                }
                MouseArea {
                    id: kastenMaus
                    anchors.fill: parent
                    anchors.margins: -5
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    enabled: !ed.druck
                    onClicked: ed.haken(dk.modelData.zeile, dk.modelData.stelle)
                }
            }
            // Trennlinie
            Rectangle {
                visible: dk.modelData.art === "linie"
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width
                height: 1
                color: ed.druck ? Qt.rgba(0, 0, 0, 0.25) : Optik.linie
            }
            // Bild
            Image {
                id: bild
                // natürliche Größe beim ersten Laden; große Bilder werden danach verkleinert geladen
                property size natur: Qt.size(0, 0)
                visible: dk.modelData.art === "bild"
                y: dk.r.height + 4
                width: natur.width > 0 ? Math.min(ed.width, natur.width) : ed.width
                height: ed._bildH[dk.modelData.ziel] ?? 200
                fillMode: Image.PreserveAspectFit
                horizontalAlignment: Image.AlignLeft
                verticalAlignment: Image.AlignTop
                asynchronous: !ed.druck
                cache: true
                source: dk.modelData.art === "bild" ? ed.bildQuelle(dk.modelData.ziel) : ""
                onStatusChanged: {
                    if (status !== Image.Ready && status !== Image.Error)
                        return;
                    if (status === Image.Ready && natur.width === 0) {
                        natur = Qt.size(implicitWidth, implicitHeight);
                        if (implicitWidth > 1600)
                            sourceSize.width = 1600;
                    }
                    const h = status === Image.Ready && natur.width > 0 ? Math.round(Math.min(480, natur.height * Math.min(1, ed.width / natur.width))) : 44;
                    if (ed._bildH[dk.modelData.ziel] !== h) {
                        const m = Object.assign({}, ed._bildH);
                        m[dk.modelData.ziel] = h;
                        ed._bildH = m;
                        const z = dk.modelData.zeile;
                        ed._behutsam(() => ed._setzeZeilen(z, z, false));
                        ed._lage++;
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    visible: bild.status !== Image.Ready
                    radius: 10
                    color: Qt.alpha(Optik.text, 0.05)
                    border.width: 1
                    border.color: Optik.linie
                    Schrift {
                        anchors.centerIn: parent
                        text: bild.status === Image.Loading ? "…" : Sprache.t("Bild nicht gefunden: %1", "Image not found: %1").arg(dk.modelData.ziel)
                        leise: true
                        groesse: Optik.klein
                    }
                }
            }
        }
    }

    // Ziehen und Ablegen: Bilder kommen in den Anhang-Ordner, Text als reiner Text
    DropArea {
        anchors.fill: parent
        enabled: !flaeche.readOnly
        onDropped: d => {
            const p = Math.max(0, flaeche.positionAt(d.x, d.y) - 1);
            if (d.hasUrls) {
                const pfade = d.urls.map(u => decodeURIComponent(String(u).replace(/^file:\/\//, ""))).filter(x => x.startsWith("/"));
                if (pfade.length > 0) {
                    einfueger.stelle = [p, p];
                    einfueger.rufe(["orchard-notizen", "anhang", "-"], JSON.stringify({ notiz: ed.notizPfad, pfade: pfade, anhang: ed.anhang }));
                }
            } else if (d.hasText)
                ed.ersetze(p, p, Zeilen.zumZeigen(d.text));
            d.accept();
        }
    }

    // Unsichtbare Ablage für die Zwischenablage (reiner Text, kein fremdes Rich Text)
    TextEdit {
        id: ablage
        visible: false
        textFormat: TextEdit.PlainText
    }
    Ruf {
        id: einfueger
        property var stelle: [0, 0]
        property bool primaer: false
        onZeile: o => {
            if (o.markdown !== undefined && o.markdown !== "")
                ed.ersetze(stelle[0], stelle[1], o.markdown);
            else if (o.leer && !primaer)
                ed._einfuegenSchlicht();
            if (o.meldung)
                ed.meldung(Sprache.deutsch ? o.meldung : (o.message ?? o.meldung));
        }
        onFertig: (code, m) => {
            if (code !== 0 && !primaer)
                ed._einfuegenSchlicht();
        }
    }

    // --- Schwebende Formatleiste über der Auswahl ---
    Rectangle {
        id: leiste
        parent: ed.ueber
        z: 50
        readonly property bool soll: ed.hatAuswahl && flaeche.activeFocus && !flaeche.readOnly && !leisteRuhe.running && ed._menueArt === ""
        readonly property point ort: {
            ed._lage;
            const r = flaeche.positionToRectangle(flaeche.selectionStart);
            return flaeche.mapToItem(ed.ueber, r.x, r.y);
        }
        visible: soll && ort.y > 40
        x: Math.max(8, Math.min(ort.x - 20, (parent ? parent.width : 0) - width - 8))
        y: ort.y - height - 8
        width: reihe.implicitWidth + 12
        height: 40
        radius: 20
        color: Optik.dunkel ? Qt.tint(Rahmen.inhalt, Qt.rgba(1, 1, 1, 0.08)) : Rahmen.inhalt
        border.width: 1
        border.color: Optik.linie
        opacity: visible ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        Row {
            id: reihe
            anchors.centerIn: parent
            spacing: 1
            Repeater {
                model: [
                    ["format_bold", Sprache.t("Fett (Strg+B)", "Bold (Ctrl+B)"), () => ed.format("**")],
                    ["format_italic", Sprache.t("Kursiv (Strg+I)", "Italic (Ctrl+I)"), () => ed.format("*")],
                    ["strikethrough_s", Sprache.t("Durchgestrichen (Strg+Umschalt+X)", "Strikethrough (Ctrl+Shift+X)"), () => ed.format("~~")],
                    ["ink_highlighter", Sprache.t("Markieren (Strg+Umschalt+H)", "Highlight (Ctrl+Shift+H)"), () => ed.format("==")],
                    ["code", Sprache.t("Code", "Code"), () => ed.format("`")],
                    ["link", Sprache.t("Link (Strg+K)", "Link (Ctrl+K)"), () => ed.verlinke()],
                    null,
                    ["format_h1", Sprache.t("Überschrift (Strg+1)", "Heading (Ctrl+1)"), () => ed.art("titel1")],
                    ["format_h2", Sprache.t("Zwischenüberschrift (Strg+2)", "Subheading (Ctrl+2)"), () => ed.art("titel2")],
                    ["format_list_bulleted", Sprache.t("Liste", "List"), () => ed.art("punkt")],
                    ["checklist", Sprache.t("Checkliste (Strg+Umschalt+L)", "Checklist (Ctrl+Shift+L)"), () => ed.art("aufgabe")],
                    ["format_quote", Sprache.t("Zitat", "Quote"), () => ed.art("zitat")]
                ]
                Item {
                    required property var modelData
                    width: modelData ? 32 : 9
                    height: 32
                    Rectangle {
                        visible: !parent.modelData
                        anchors.centerIn: parent
                        width: 1
                        height: 18
                        color: Optik.linie
                    }
                    Knopf {
                        visible: !!parent.modelData
                        anchors.fill: parent
                        flach: true
                        symbol: parent.modelData ? parent.modelData[0] : ""
                        symbolGroesse: 18
                        Accessible.name: parent.modelData ? parent.modelData[1] : ""
                        onGedrueckt: parent.modelData[2]()
                    }
                }
            }
        }
    }

    // --- Menü für „/“ (Blöcke) und [[ (Verweise) ---
    Rectangle {
        id: befehlsMenue
        parent: ed.ueber
        z: 51
        readonly property point ort: {
            ed._lage;
            ed.version;
            const r = flaeche.positionToRectangle(Math.max(1, ed._menueVon));
            return flaeche.mapToItem(ed.ueber, r.x, r.y + r.height);
        }
        visible: ed._menueArt !== "" && ed._menuePunkte.length > 0 && flaeche.activeFocus
        readonly property bool oben: parent && ort.y + height + 8 > parent.height
        x: Math.max(8, Math.min(ort.x - 8, (parent ? parent.width : 0) - width - 8))
        y: oben ? ort.y - height - 30 : ort.y + 6
        width: 260
        height: Math.min(spalteM.implicitHeight + 12, 330)
        radius: Math.min(14, Optik.rundung)
        color: Optik.dunkel ? Qt.tint(Rahmen.inhalt, Qt.rgba(1, 1, 1, 0.08)) : Rahmen.inhalt
        border.width: 1
        border.color: Optik.linie
        Flickable {
            id: rolleM
            anchors.fill: parent
            anchors.margins: 6
            contentHeight: spalteM.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentY: Math.max(0, Math.min(ed._menueStelle * 34 - height / 2, contentHeight - height))
            Column {
                id: spalteM
                width: rolleM.width
                Schrift {
                    x: 8
                    height: 24
                    verticalAlignment: Text.AlignVCenter
                    text: ed._menueArt === "verweis" ? Sprache.t("Verweis auf Notiz", "Link to note") : Sprache.t("Block einfügen", "Insert block")
                    leise: true
                    groesse: Optik.klein
                }
                Repeater {
                    model: ed._menuePunkte
                    Rectangle {
                        required property var modelData
                        required property int index
                        width: spalteM.width
                        height: 34
                        radius: 8
                        color: index === ed._menueStelle ? Optik.beruehrt : "transparent"
                        Symbol {
                            x: 9
                            anchors.verticalCenter: parent.verticalCenter
                            name: parent.modelData.symbol
                            groesse: 18
                            color: Optik.text
                        }
                        Schrift {
                            x: 38
                            width: parent.width - 46
                            anchors.verticalCenter: parent.verticalCenter
                            text: parent.modelData.text
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            onEntered: ed._menueStelle = parent.index
                            onClicked: ed._waehle(parent.modelData)
                        }
                    }
                }
            }
        }
    }
}
