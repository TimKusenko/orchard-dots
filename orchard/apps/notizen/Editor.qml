import QtQuick
import QtQuick.Dialogs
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
    readonly property int zeichen: {
        _ruhig;
        return E.zeichen(md);
    }
    // Sichtbarer Bereich (px im Editor), Deko gibt es nur dort; beim Drucken überall
    property real sichtOben: 0
    property real sichtUnten: 100000
    readonly property int auswahlWoerter: hatAuswahl ? E.woerter(md.slice(auswahlVon, auswahlBis)) : 0
    property var treffer: [] // Fundstellen der Suche
    property int trefferLaenge: 0
    property int trefferJetzt: -1
    property bool notfall: false // Rich Text hat den Text verändert: schlicht weiter, nichts geht verloren
    // Einfache Ansicht: reiner Text ohne Formatierung (nach einem Absturz mit dieser Notiz, auf Wunsch
    // oder bei sehr großen Notizen) – das Rich-Text-Layout von Qt bleibt dann ganz außen vor.
    property bool schlicht: false
    readonly property int grenzeGross: 300000 // ab so vielen Zeichen von selbst einfach
    readonly property bool einfach: notfall && (schlicht || md.length > grenzeGross)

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
    readonly property var _dekoSicht: notfall ? [] : _deko.filter(d => d.bisZeile >= _von && d.zeile <= _bis)
    property int _lage: 0 // zählt Layout-Änderungen, damit die Deko nachrückt

    readonly property var farbwerte: ({
            text: String(druck ? "#16171a" : Optik.text),
            leise: String(druck ? Qt.rgba(0.09, 0.09, 0.1, 0.6) : Optik.leise),
            akzent: String(Optik.akzent),
            code: String(druck ? Qt.rgba(0, 0, 0, 0.06) : Optik.beruehrt),
            mark: String(Qt.alpha(Optik.akzent, 0.28)),
            chip: String(druck ? Qt.rgba(0, 0, 0, 0.06) : Qt.alpha(Optik.akzent, 0.16)),
            fest: Optik.schriftFest,
            groesse: flaeche.font.pixelSize,
            abstand: ({ eng: 0.9, normal: 1, luftig: 1.15 })[String(Einstellungen.wert("notizen.abstand", "normal"))] ?? 1,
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
        const t = String(text);
        notfall = schlicht || t.length > grenzeGross;
        // Erst den alten Text weg, dann die neuen Zeilen: so zeigen Deko und Leisten nie Stellen
        // des neuen Markdowns in einem Dokument, das noch den alten Text hat.
        _intern = true;
        flaeche.text = "";
        _intern = false;
        _deko = [];
        _dekoText = "";
        treffer = [];
        md = t;
        info = E.analysiere(md);
        anf = E.anfaenge(md);
        _verlauf = E.neuerVerlauf();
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
            // Erst ganz leeren: sonst erbt der reine Text das Format des unsichtbaren Kopf-Absatzes (1 px)
            if (flaeche.textFormat !== TextEdit.PlainText) {
                flaeche.clear();
                flaeche.textFormat = TextEdit.PlainText;
            }
            flaeche.clear();
            flaeche.text = "\n" + md;
            _intern = false;
            return;
        }
        const s = hatAuswahl ? [auswahlVon, auswahlBis] : null;
        const k = c === undefined ? cursor : c;
        _intern = true;
        if (flaeche.textFormat !== TextEdit.RichText) // nach einfacher Ansicht wieder mit Formatierung
            flaeche.textFormat = TextEdit.RichText;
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
        // Markdown-Kürzel: „[] “ am Zeilenanfang wird eine Aufgabe
        const k = einzeilig ? E.kurz(md, anf, d) : null;
        if (k) {
            _nachAenderung(d, false);
            ersetze(k.von, k.bis, k.neu, k.a, k.b);
            return;
        }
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
        } else if ((altInfo[za]?.art === "kopf" || info[za]?.art === "kopf") && za === 0) {
            // Kopfdaten (versteckte Zeilen oben): ganz neu setzen – stückweise erbte die erste sichtbare
            // Zeile sonst das Absatzformat der versteckten und rutschte um eine Zeile nach unten
            _intern = false;
            voll(a ?? von + neu.length);
            _intern = true;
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

    // Ein Bild ist fertig geladen und braucht Platz: die Zeile neu setzen – aber erst, wenn das Tippen
    // nachgezogen ist (sonst gingen Zeichen verloren) und nicht mitten in einer anderen Änderung.
    function _bildNeu(z) {
        Qt.callLater(() => {
            if (ed.notfall)
                return;
            ed.abgleichJetzt();
            if (z >= 0 && z < ed.info.length && ed.info[z].art === "bild") {
                ed._behutsam(() => ed._setzeZeilen(z, z, false));
                ed._lage++;
            }
        });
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
        const p = anf[i] + 1 + (off || 0);
        // Dokument und Markdown kurz nicht deckungsgleich (mitten im Setzen): nichts abfragen
        if (p > flaeche.length)
            return Qt.rect(0, 0, 0, 0);
        return flaeche.positionToRectangle(p);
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
    function unterstreiche() {
        aenderung(E.umschalteTag(md, auswahlVon, auswahlBis, "<u>", "</u>"));
        fokus();
    }
    // art: „farbe“ (Text) oder „mark“ (Marker); wert "" nimmt die Farbe weg
    function faerbe(art, wert) {
        aenderung(E.faerbe(md, auswahlVon, auswahlBis, art, wert));
        _farbenAuf = false;
        fokus();
    }
    property bool _farbenAuf: false
    // Aufklapp-Block auf/zu; steht der Cursor im Inhalt, der zugeht, kommt er ans Ende des Titels
    function klappe(zeile) {
        abgleichJetzt();
        const r = E.klappUm(md, info, anf, zeile);
        if (!r)
            return;
        const k = info[zeile]?.art === "klappkopf" ? zeile - 1 : zeile;
        const u = E.blockUmfang(info, k);
        const d = r.neu.length - (r.bis - r.von);
        let c = cursor;
        const cz = E.zeileVon(anf, c);
        if (u && info[k].offen && cz > k + 1 && cz <= u[1] && info[k + 1]?.art === "klappkopf")
            c = anf[k + 1] + info[k + 1].ende;
        const neu = c > r.von ? c + d : c;
        ersetze(r.von, r.bis, r.neu, neu, neu);
    }
    function springeAnker(name) {
        const p = E.ankerStelle(md, info, name);
        if (p >= 0)
            geheZu(p);
        else
            meldung(Sprache.t("Keine Überschrift „%1“", "No heading “%1”").arg(name));
    }
    // Menü am Griff für den Block mit den Zeilen a..b
    function blockMenue(a, b, x, y) {
        const x0 = info[a] ?? { art: "leer" };
        const umwandelbar = /^(absatz|titel|punkt|nummer|aufgabe|zitat)$/.test(x0.art);
        const an = anf[a];
        const umwandeln = [["absatz", "notes", Sprache.t("Text", "Text")], ["titel1", "format_h1", Sprache.t("Überschrift 1", "Heading 1")], ["titel2", "format_h2", Sprache.t("Überschrift 2", "Heading 2")], ["titel3", "format_h3", Sprache.t("Überschrift 3", "Heading 3")], ["punkt", "format_list_bulleted", Sprache.t("Liste", "Bulleted list")], ["nummer", "format_list_numbered", Sprache.t("Nummerierte Liste", "Numbered list")], ["aufgabe", "checklist", Sprache.t("Checkliste", "Checklist")], ["zitat", "format_quote", Sprache.t("Zitat", "Quote")]].map(w => ({
                    symbol: w[1],
                    text: w[2],
                    aus: (x0.art === "titel" ? "titel" + x0.ebene : x0.art) === w[0],
                    tun: () => ed.aenderung(E.setzeArt(ed.md, an, an, w[0]))
                }));
        const l = [];
        if (umwandelbar)
            l.push({ symbol: "swap_horiz", text: Sprache.t("Umwandeln in …", "Turn into …"), tun: () => Qt.callLater(() => ed.menue(x, y, umwandeln)) }, null);
        if (x0.art === "klapp")
            l.push({ symbol: x0.offen ? "unfold_less" : "unfold_more", text: x0.offen ? Sprache.t("Zuklappen", "Collapse") : Sprache.t("Aufklappen", "Expand"), tun: () => ed.klappe(a) }, { symbol: "format_indent_decrease", text: Sprache.t("Aufklapp-Block auflösen", "Remove toggle"), tun: () => ed.aenderung(E.klappWeg(ed.md, ed.info, ed.anf, a)) }, null);
        if (x0.art === "zaun")
            l.push({ symbol: "content_copy", text: Sprache.t("Code kopieren", "Copy code"), tun: () => ed.kopiereCode(a, b) }, null);
        const davor = a > 0 ? (E.blockUmfang(info, a - 1) ?? [a - 1, a - 1])[0] : 0;
        const danach = b + 1 < anf.length ? (E.blockUmfang(info, b + 1) ?? [b + 1, b + 1])[1] + 1 : b + 1;
        l.push({ symbol: "add", text: Sprache.t("Darunter einfügen", "Insert below"), tun: () => ed.darunter(b) }, { symbol: "library_add", text: Sprache.t("Duplizieren", "Duplicate"), tun: () => ed.aenderung(E.dupliziereBlock(ed.md, a, b)) }, { symbol: "arrow_upward", text: Sprache.t("Nach oben", "Move up"), aus: a === 0, tun: () => ed._ziehe(a, b, davor) }, { symbol: "arrow_downward", text: Sprache.t("Nach unten", "Move down"), aus: b + 1 >= anf.length, tun: () => ed._ziehe(a, b, danach) }, null, { symbol: "delete", text: Sprache.t("Löschen", "Delete"), gefahr: true, tun: () => ed.aenderung(E.loescheBlock(ed.md, a, b)) });
        menue(x, y, l);
    }
    function _ziehe(a, b, ziel) {
        abgleichJetzt();
        aenderung(E.verschiebeBlock(md, a, b, ziel));
    }
    // Neue leere Zeile hinter Zeile b, der Cursor steht darin
    function darunter(b) {
        abgleichJetzt();
        const ende = b + 1 < anf.length ? anf[b + 1] - 1 : md.length;
        ersetze(ende, ende, "\n", ende + 1, ende + 1);
        fokus();
    }
    function kopiereCode(a, b) {
        const zu = info[b]?.art === "zaun" && b > a ? b - 1 : b;
        const t = zu >= a + 1 ? md.slice(anf[a + 1], zu + 1 < anf.length ? anf[zu + 1] - 1 : md.length) : "";
        ablage.text = t;
        ablage.selectAll();
        ablage.copy();
        ablage.text = "";
        meldung(Sprache.t("Code kopiert", "Code copied"));
    }
    // Enter mit Sonderfall → true, wenn erledigt
    function _sonderEnter() {
        abgleichJetzt();
        const z = E.zeileVon(anf, cursor), x = info[z];
        if (!x)
            return false;
        if (x.art === "klappkopf" || x.art === "datei") {
            // Neue Zeile hinter dem Titel (in den Block hinein) oder hinter dem Anhang; zugeklappt erst aufklappen
            if (x.art === "klappkopf" && !x.offen)
                klappe(z);
            const ende = z + 1 < anf.length ? anf[z + 1] - 1 : md.length;
            ersetze(ende, ende, "\n", ende + 1, ende + 1);
            return true;
        }
        const r = E.zaunZu(md, info, anf, z);
        if (r && cursor === (z + 1 < anf.length ? anf[z + 1] - 1 : md.length)) {
            aenderung(r);
            return true;
        }
        return false;
    }
    function _amEndeVersteckt() {
        const z = E.zeileVon(anf, cursor), x = info[z];
        return !!x && (x.art === "klappkopf" || x.art === "datei") && cursor === anf[z] + x.ende;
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
        else if (id.startsWith("callout:")) {
            const typ = id.slice(8), t = { info: Sprache.t("Hinweis", "Note"), tip: Sprache.t("Tipp", "Tip"), warning: Sprache.t("Achtung", "Careful") }[typ] ?? "";
            const kopf = "> [!" + typ + "] " + t + "\n> ";
            block(kopf + "\n", kopf.length);
        } else if (id === "spalten2" || id === "spalten3")
            block(E.spaltenTabelle(id === "spalten2" ? 2 : 3, de), 2);
        else if (id === "erwaehnung") {
            setzeEin("@");
            _oeffneMenue("erwaehnung", cursor);
        }
        else if (id === "bild")
            bildWahl.open();
        else if (id === "datei")
            dateiWahl.open();
        else if (id === "aufklapp")
            block(E.aufklappText(), E.aufklappCursor());
        else if (id === "inhalt") {
            const t = E.inhaltsverzeichnis(md, info);
            if (t === "")
                meldung(Sprache.t("Noch keine Überschriften für ein Inhaltsverzeichnis", "No headings for a table of contents yet"));
            else
                block(t + "\n", t.length + 1);
        } else if (id === "verweis") {
            setzeEin("[[");
            _oeffneMenue("verweis", cursor);
        } else if (id === "datum")
            setzeEin("@" + E.datumText(new Date(), de) + " ");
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
        einfueger.alsBlock = false;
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
        const de = Sprache.deutsch;
        if (_menueArt === "befehl")
            return E.filtere(E.befehle(de), _menueFrage, de).map(b => ({ id: b.id, symbol: b.symbol, text: de ? b.de : b.en, info: de ? b.ide : b.ien, bsp: b.bsp, gruppe: de ? b.gde : b.gen }));
        if (_menueArt === "erwaehnung") {
            const f = _menueFrage.toLowerCase();
            const tage = E.datumsVorschlaege(new Date(), de).filter(d => f === "" || d.text.toLowerCase().startsWith(f)).map(d => Object.assign(d, { symbol: "today", gruppe: Sprache.t("Datum", "Date") }));
            const seiten = titel.filter(t => f === "" || t.toLowerCase().includes(f)).slice(0, 6).map(t => ({ id: "seite:" + t, symbol: "description", text: t, info: Sprache.t("Verweis – die Seite zeigt ihn als Rückverweis", "Link – shown on that page as a backlink"), gruppe: Sprache.t("Seiten", "Pages") }));
            return tage.concat(seiten);
        }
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
            if (p < _menueVon || E.zeileVon(anf, _menueVon) !== z || f.length > 40 || /\s\s/.test(f) || (_menueArt === "verweis" && /[\]|]/.test(f)) || (_menuePunkte.length === 0 && f.length > 2 && _menueArt !== "verweis") || (_menueArt === "erwaehnung" && /\s$/.test(f) && _menuePunkte.length === 0))
                _schliesseMenue();
            return;
        }
        if (d.alt === "" && d.neu === "/" && /(^|\s)\/$/.test(vor.slice(info[z]?.marke && info[z].art !== "titel" ? info[z].marke : 0)) && info[z]?.art !== "code")
            _oeffneMenue("befehl", p);
        else if (d.alt === "" && d.neu === "[" && vor.endsWith("[[") && titel.length > 0)
            _oeffneMenue("verweis", p);
        else if (d.alt === "" && d.neu === "@" && /(^|[\s(])@$/.test(vor) && info[z]?.art !== "code")
            _oeffneMenue("erwaehnung", p);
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
        } else if (a === "erwaehnung") {
            // „@“ samt Getipptem wird ein Datum-Chip oder ein Verweis auf die Seite
            const t = punkt.id.startsWith("datum:") ? "@" + punkt.id.slice(6) + " " : "[[" + punkt.id.slice(6) + "]] ";
            ersetze(von - 1, cursor, t);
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
            ed._farbenAuf = false;
        }
        function onSelectionEndChanged() {
            leisteRuhe.restart();
            ed._farbenAuf = false;
        }
    }

    // --- Hintergrund-Deko: Code, Tabellen, Zitate, Suchtreffer ---
    Repeater {
        model: ed._dekoSicht.filter(d => d.art === "code" || d.art === "tabelle" || d.art === "zitat" || d.art === "datei")
        Rectangle {
            required property var modelData
            readonly property real links: modelData.links || 0
            readonly property bool istDatei: modelData.art === "datei"
            // Anhang: Karte bis hinter den Namen (dort sitzt der Knopf zum Öffnen)
            readonly property real dateiEnde: istDatei ? ed._rect(modelData.zeile, modelData.stelle).x + 40 : 0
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
            x: istDatei ? links : modelData.art === "zitat" ? 4 + links : modelData.art === "tabelle" && striche.length > 1 ? striche[0] + halb - 6 : links
            y: a.y - (modelData.art === "zitat" ? 0 : istDatei ? 7 : 4)
            width: istDatei ? Math.min(ed.width - links, Math.max(160, dateiEnde - links)) : modelData.art === "zitat" ? 3 : modelData.art === "tabelle" && striche.length > 1 ? striche[striche.length - 1] - striche[0] + 12 : ed.width - links
            height: istDatei ? a.height + 14 : Math.max(4, (modelData.art === "zitat" ? b.y + b.height : Math.min(unten, b.y + b.height + 4)) - y)
            radius: modelData.art === "zitat" ? 1.5 : modelData.art === "tabelle" ? 8 : 10
            color: modelData.art === "zitat" ? Qt.alpha(Optik.akzent, 0.7) : modelData.art === "tabelle" ? "transparent" : ed.druck ? Qt.rgba(0, 0, 0, 0.045) : Qt.alpha(Optik.text, Optik.dunkel ? 0.06 : 0.04)
            border.width: modelData.art === "tabelle" || istDatei ? 1 : 0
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
    // Hinweis-Kästen („> [!info] …“): getönter Kasten mit Symbol je nach Art
    Repeater {
        model: ed._dekoSicht.filter(d => d.art === "callout")
        Rectangle {
            required property var modelData
            readonly property rect a: ed._rect(modelData.zeile)
            readonly property rect b: ed._rect(modelData.bisZeile)
            readonly property string typ: modelData.text
            readonly property color ton: /^(warning|caution|danger|attention|error|bug|fail)/.test(typ) ? Optik.warnung : /^(tip|hint|success|check|done|important)/.test(typ) ? Optik.gut : Optik.akzent
            x: modelData.links || 0
            y: a.y - 10
            width: ed.width - x
            height: Math.max(a.height + 20, b.y + b.height + 10 - y)
            radius: 10
            color: ed.druck ? Qt.rgba(0, 0, 0, 0.045) : Qt.alpha(ton, Optik.dunkel ? 0.13 : 0.1)
            border.width: 1
            border.color: Qt.alpha(ton, ed.druck ? 0.5 : 0.32)
            Symbol {
                x: 14
                y: 10 + (parent.a.height - 20) / 2
                name: /^(warning|caution|danger|attention|error|bug|fail)/.test(parent.typ) ? "warning" : /^(tip|hint)/.test(parent.typ) ? "lightbulb" : /^(success|check|done)/.test(parent.typ) ? "check_circle" : /^(question|faq|help)/.test(parent.typ) ? "help" : /^(quote|cite)/.test(parent.typ) ? "format_quote" : "info"
                groesse: 20
                color: parent.ton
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
                return modelData + 1 <= flaeche.length ? flaeche.positionToRectangle(modelData + 1) : Qt.rect(0, 0, 0, 0);
            }
            readonly property rect b: {
                ed._lage;
                ed.version;
                return modelData + 1 + ed.trefferLaenge <= flaeche.length ? flaeche.positionToRectangle(modelData + 1 + ed.trefferLaenge) : Qt.rect(0, 0, 0, 0);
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
        // Einstellungen → Notizen: Schriftart und -größe des Textes (0 = wie die Oberfläche)
        font.family: ({ serif: "serif", fest: Optik.schriftFest })[String(Einstellungen.wert("notizen.schrift", "standard"))] ?? Optik.schrift
        font.pixelSize: Number(Einstellungen.wert("notizen.groesse", 0)) > 0 ? Number(Einstellungen.wert("notizen.groesse", 0)) : Optik.gross + 2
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
            } else if (strg && !um && e.key === Qt.Key_U) {
                ed.unterstreiche();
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
            } else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && !um && !ed.hatAuswahl && ed._sonderEnter()) {
                // Aufklapp-Titel, Anhang, Codezaun: erledigt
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
            } else if (e.key === Qt.Key_Delete && !ed.hatAuswahl && ed._amEndeVersteckt()) {
                // am Ende eines Aufklapp-Titels oder Anhangs: nichts von den versteckten Zeichen löschen
            } else if (e.key === Qt.Key_Backspace && !ed.hatAuswahl) {
                ed.abgleichJetzt();
                const z = E.zeileVon(ed.anf, ed.cursor), x = ed.info[z];
                if (x && x.art === "klappkopf" && ed.cursor === ed.anf[z] + x.marke) {
                    ed.aenderung(E.klappWeg(ed.md, ed.info, ed.anf, z)); // Rücktaste am Titelanfang: Block auflösen
                } else if (x && x.art === "datei" && ed.cursor === ed.anf[z] + x.marke) {
                    ed.aenderung(E.loescheBlock(ed.md, z, z)); // Anhang-Zeile ganz weg (Strg+Z holt sie zurück)
                } else if (x && x.marke && x.art !== "titel" && ed.cursor === ed.anf[z] + x.marke) {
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
                    { symbol: "format_underlined", text: Sprache.t("Unterstrichen", "Underline"), taste: "Strg+U", aus: !schreib, tun: () => ed.unterstreiche() },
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
        model: ed._dekoSicht.filter(d => d.art !== "code" && d.art !== "tabelle" && d.art !== "zitat" && d.art !== "callout")
        Item {
            id: dk
            required property var modelData
            readonly property rect r: ed._rect(modelData.zeile, modelData.marke)
            readonly property real links: (modelData.links || 0) + (modelData.art === "linie" || modelData.art === "bild" || modelData.art === "klapp" || modelData.art === "datei" ? 0 : 28 * modelData.ebene)
            x: links
            y: r.y
            width: modelData.art === "linie" || modelData.art === "bild" ? ed.width - links : modelData.art === "datei" ? 38 : modelData.art === "klapp" ? 26 : 28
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
                font.family: flaeche.font.family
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
            // Aufklapp-Block: Dreieck (Klick klappt), leerer Titel zeigt einen Hinweis
            Symbol {
                visible: dk.modelData.art === "klapp"
                anchors.verticalCenter: parent.verticalCenter
                x: 1
                name: "arrow_right"
                groesse: 24
                rotation: dk.modelData.an ? 90 : 0
                color: klappMaus.containsMouse ? Optik.akzent : ed.druck ? ed.farbwerte.text : Optik.leise
                Behavior on rotation {
                    NumberAnimation {
                        duration: Bewegung.effekt
                    }
                }
                MouseArea {
                    id: klappMaus
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    enabled: !ed.druck && !ed.gesperrt
                    onClicked: ed.klappe(dk.modelData.zeile)
                }
            }
            Text {
                visible: dk.modelData.art === "klapp" && dk.modelData.text === "leer" && !ed.druck
                x: 26
                anchors.verticalCenter: parent.verticalCenter
                text: Sprache.t("Titel zum Aufklappen", "Toggle title")
                color: Optik.leise
                font.family: flaeche.font.family
                font.pixelSize: flaeche.font.pixelSize
                font.weight: Font.DemiBold
            }
            // Anhang: Symbol nach Dateiart, rechts hinter dem Namen ein Knopf zum Öffnen
            Symbol {
                visible: dk.modelData.art === "datei"
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                name: {
                    const z = dk.modelData.ziel.toLowerCase();
                    return /\.pdf$/.test(z) ? "picture_as_pdf" : /\.(zip|tar|gz|xz|7z|rar)$/.test(z) ? "folder_zip" : /\.(mp3|ogg|flac|wav|m4a|opus)$/.test(z) ? "audio_file" : /\.(mp4|mkv|webm|mov)$/.test(z) ? "video_file" : /\.(txt|odt|doc|docx|rtf)$/.test(z) ? "description" : /\.(ods|xls|xlsx|csv)$/.test(z) ? "table_view" : "draft";
                }
                groesse: 20
                color: ed.druck ? ed.farbwerte.text : Optik.akzent
            }
            Knopf {
                visible: dk.modelData.art === "datei" && !ed.druck
                x: ed._rect(dk.modelData.zeile, dk.modelData.stelle).x - dk.links + 6
                anchors.verticalCenter: parent.verticalCenter
                width: 26
                height: 26
                flach: true
                symbol: "open_in_new"
                symbolGroesse: 16
                Accessible.name: Sprache.t("Öffnen", "Open")
                onGedrueckt: Qt.openUrlExternally(ed.bildQuelle(dk.modelData.ziel))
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
                // Nie in voller Größe dekodieren (Fotos mit 50 Megapixeln kosten sonst Hunderte MB)
                sourceSize.width: 1600
                visible: dk.modelData.art === "bild"
                y: dk.r.height + 4
                width: natur.width > 0 ? Math.min(ed.width - dk.links, natur.width) : ed.width - dk.links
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
                    if (status === Image.Ready && natur.width === 0)
                        natur = Qt.size(implicitWidth, implicitHeight);
                    const h = status === Image.Ready && natur.width > 0 ? Math.round(Math.min(480, natur.height * Math.min(1, ed.width / natur.width))) : 44;
                    if (ed._bildH[dk.modelData.ziel] !== h) {
                        const m = Object.assign({}, ed._bildH);
                        m[dk.modelData.ziel] = h;
                        ed._bildH = m;
                        ed._bildNeu(dk.modelData.zeile);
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

    // Kopf eines Codeblocks: Sprache und Kopieren
    Repeater {
        model: ed.druck ? [] : ed._dekoSicht.filter(d => d.art === "code" && ed.info[d.zeile]?.art === "zaun" && !ed.info[d.zeile].ende)
        Row {
            required property var modelData
            readonly property rect r: ed._rect(modelData.zeile)
            anchors.right: parent.right
            anchors.rightMargin: 6
            y: r.y - 3
            spacing: 2
            Text {
                anchors.verticalCenter: parent.verticalCenter
                text: parent.modelData.text
                color: Optik.leise
                font.family: Optik.schriftFest
                font.pixelSize: Optik.klein
            }
            Knopf {
                width: 24
                height: 24
                flach: true
                symbol: "content_copy"
                symbolGroesse: 14
                Accessible.name: Sprache.t("Code kopieren", "Copy code")
                onGedrueckt: {
                    const u = E.blockUmfang(ed.info, parent.modelData.zeile);
                    if (u)
                        ed.kopiereCode(u[0], u[1]);
                }
            }
        }
    }

    // --- Griff links neben dem Block unter der Maus: ziehen verschiebt den Block, Klick öffnet sein Menü ---
    property var _griff: null // [a, b]: Zeilen des Blocks unter der Maus
    property int _ziel: -1 // beim Ziehen: Zeile, vor die der Block kommt
    function _zeileBeiY(y) {
        return E.zeileVon(anf, Math.max(0, flaeche.positionAt(Math.min(60, flaeche.width), Math.max(0, y)) - 1));
    }
    function _griffBei(y) {
        const u = E.blockUmfang(info, _zeileBeiY(y));
        if (!u)
            _griff = null;
        else if (!_griff || _griff[0] !== u[0] || _griff[1] !== u[1])
            _griff = u;
    }
    function _zielBei(y) {
        const z = _zeileBeiY(y);
        const u = E.blockUmfang(info, z) ?? [z, z];
        const oben = _rect(u[0]).y, unten = u[1] + 1 < anf.length ? _rect(u[1] + 1).y : flaeche.contentHeight;
        return y < (oben + unten) / 2 ? u[0] : u[1] + 1;
    }
    HoverHandler {
        id: schwebe
        enabled: !ed.druck && !flaeche.readOnly
        onPointChanged: if (hovered && !griffMaus.pressed)
            ed._griffBei(point.position.y)
    }
    Item {
        id: griff
        readonly property int zeile: ed._griff ? (ed.info[ed._griff[0]]?.art === "klapp" ? ed._griff[0] + 1 : ed._griff[0]) : -1
        readonly property rect r: zeile >= 0 && zeile < ed.anf.length ? ed._rect(zeile) : Qt.rect(0, 0, 0, 0)
        readonly property var x0: ed.info[zeile] ?? { art: "leer" }
        visible: !ed.druck && !flaeche.readOnly && zeile >= 0 && (schwebe.hovered || griffMaus.containsMouse || griffMaus.pressed)
        x: 26 * (x0.klapp || 0) + (/^(punkt|nummer|aufgabe)$/.test(x0.art) ? 28 * x0.ebene : 0) - 30
        y: r.y + Math.max(0, (Math.min(r.height, 40) - height) / 2)
        width: 22
        height: 26
        Rectangle {
            anchors.fill: parent
            radius: 6
            color: griffMaus.containsMouse || griffMaus.pressed ? Optik.beruehrt : "transparent"
        }
        Symbol {
            anchors.centerIn: parent
            name: "drag_indicator"
            groesse: 18
            color: griffMaus.containsMouse ? Optik.text : Optik.leise
        }
        MouseArea {
            id: griffMaus
            property real start: 0
            property bool zieht: false
            property var quelle: null
            anchors.fill: parent
            hoverEnabled: true
            preventStealing: true
            cursorShape: zieht ? Qt.ClosedHandCursor : Qt.OpenHandCursor
            Accessible.name: Sprache.t("Block verschieben oder Blockmenü", "Move block or block menu")
            onPressed: m => {
                ed.abgleichJetzt();
                start = mapToItem(flaeche, m.x, m.y).y;
                zieht = false;
                quelle = ed._griff ? ed._griff.slice() : null;
            }
            onPositionChanged: m => {
                if (!pressed || !quelle)
                    return;
                const y = mapToItem(flaeche, m.x, m.y).y;
                if (!zieht && Math.abs(y - start) > 5)
                    zieht = true;
                if (zieht) {
                    ed._ziel = ed._zielBei(y);
                    ed.zeige(Qt.rect(0, y - 40, 1, 80));
                }
            }
            onReleased: {
                if (zieht && quelle && ed._ziel >= 0)
                    ed._ziehe(quelle[0], quelle[1], ed._ziel);
                else if (!zieht && quelle) {
                    const p = griff.mapToItem(ed.ueber, 0, griff.height + 2);
                    ed.blockMenue(quelle[0], quelle[1], p.x, p.y);
                }
                ed._ziel = -1;
                zieht = false;
            }
            onCanceled: {
                ed._ziel = -1;
                zieht = false;
            }
        }
    }
    // Wohin der gezogene Block kommt
    Rectangle {
        visible: ed._ziel >= 0
        x: 0
        y: (ed._ziel >= 0 && ed._ziel < ed.anf.length ? ed._rect(ed._ziel).y : flaeche.contentHeight) - 2
        width: ed.width
        height: 3
        radius: 1.5
        color: Optik.akzent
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
                    einfueger.alsBlock = false;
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
    // Bild oder Datei aus dem „/“-Menü: kommt in den Anhang-Ordner und als eigener Block in die Notiz
    function _haengeAn(urls) {
        const pfade = urls.map(u => decodeURIComponent(String(u).replace(/^file:\/\//, ""))).filter(x => x.startsWith("/"));
        if (pfade.length === 0 || notizPfad === "")
            return;
        einfueger.alsBlock = true;
        einfueger.stelle = [cursor, cursor];
        einfueger.rufe(["orchard-notizen", "anhang", "-"], JSON.stringify({ notiz: notizPfad, pfade: pfade, anhang: anhang }));
    }
    FileDialog {
        id: bildWahl
        title: Sprache.t("Bild einfügen", "Insert image")
        fileMode: FileDialog.OpenFiles
        nameFilters: [Sprache.t("Bilder", "Images") + " (*.png *.jpg *.jpeg *.gif *.webp *.svg *.bmp *.avif)"]
        onAccepted: ed._haengeAn(selectedFiles)
    }
    FileDialog {
        id: dateiWahl
        title: Sprache.t("Datei anhängen", "Attach file")
        fileMode: FileDialog.OpenFiles
        onAccepted: ed._haengeAn(selectedFiles)
    }
    Ruf {
        id: einfueger
        property var stelle: [0, 0]
        property bool primaer: false
        property bool alsBlock: false
        onZeile: o => {
            if (o.markdown !== undefined && o.markdown !== "" && alsBlock) {
                alsBlock = false;
                ed.block(o.markdown + "\n");
            } else if (o.markdown !== undefined && o.markdown !== "")
                ed.ersetze(stelle[0], stelle[1], o.markdown);
            else if (o.leer && !primaer)
                ed._einfuegenSchlicht();
            if (o.meldung)
                ed.meldung(Sprache.deutsch ? o.meldung : (o.message ?? o.meldung));
        }
        onFertig: (code, m) => {
            if (code !== 0 && alsBlock)
                ed.meldung(m);
            else if (code !== 0 && !primaer)
                ed._einfuegenSchlicht();
            alsBlock = false;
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
            if (!ed.hatAuswahl)
                return Qt.point(0, 0);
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
                    ["format_underlined", Sprache.t("Unterstrichen (Strg+U)", "Underline (Ctrl+U)"), () => ed.unterstreiche()],
                    ["strikethrough_s", Sprache.t("Durchgestrichen (Strg+Umschalt+X)", "Strikethrough (Ctrl+Shift+X)"), () => ed.format("~~")],
                    ["ink_highlighter", Sprache.t("Markieren (Strg+Umschalt+H)", "Highlight (Ctrl+Shift+H)"), () => ed.format("==")],
                    ["code", Sprache.t("Code", "Code"), () => ed.format("`")],
                    ["link", Sprache.t("Link (Strg+K)", "Link (Ctrl+K)"), () => ed.verlinke()],
                    ["palette", Sprache.t("Farbe und Marker", "Colour and highlight"), () => ed._farbenAuf = !ed._farbenAuf],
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

    // Farben für Text und Marker (aus der Formatleiste)
    Rectangle {
        id: farbLeiste
        parent: ed.ueber
        z: 52
        visible: ed._farbenAuf && leiste.visible
        x: leiste.x
        y: leiste.y - height - 6 > 8 ? leiste.y - height - 6 : leiste.y + leiste.height + 6
        width: farbSpalte.implicitWidth + 20
        height: farbSpalte.implicitHeight + 16
        radius: 14
        color: Optik.dunkel ? Qt.tint(Rahmen.inhalt, Qt.rgba(1, 1, 1, 0.08)) : Rahmen.inhalt
        border.width: 1
        border.color: Optik.linie
        Column {
            id: farbSpalte
            x: 10
            y: 8
            spacing: 6
            Repeater {
                model: [["farbe", Sprache.t("Text", "Text")], ["mark", Sprache.t("Marker", "Highlight")]]
                Row {
                    id: farbReihe
                    required property var modelData
                    spacing: 4
                    Text {
                        width: 58
                        anchors.verticalCenter: parent.verticalCenter
                        text: farbReihe.modelData[1]
                        color: Optik.leise
                        font.family: Optik.schrift
                        font.pixelSize: Optik.klein
                    }
                    Repeater {
                        model: E.farben()
                        Rectangle {
                            required property var modelData
                            width: 24
                            height: 24
                            radius: 12
                            color: farbReihe.modelData[0] === "mark" ? Qt.alpha(modelData.wert, 0.35) : "transparent"
                            border.width: farbMaus.containsMouse ? 2 : 1
                            border.color: farbMaus.containsMouse ? Optik.akzent : Optik.linie
                            Text {
                                anchors.centerIn: parent
                                visible: farbReihe.modelData[0] === "farbe"
                                text: "A"
                                color: parent.modelData.wert
                                font.family: Optik.schrift
                                font.pixelSize: 14
                                font.weight: Font.Bold
                            }
                            MouseArea {
                                id: farbMaus
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                Accessible.name: Sprache.deutsch ? parent.modelData.de : parent.modelData.en
                                onClicked: ed.faerbe(farbReihe.modelData[0], parent.modelData.wert)
                            }
                        }
                    }
                    Knopf {
                        width: 26
                        height: 26
                        flach: true
                        symbol: "format_color_reset"
                        symbolGroesse: 16
                        Accessible.name: Sprache.t("Ohne Farbe", "No colour")
                        onGedrueckt: ed.faerbe(farbReihe.modelData[0], "")
                    }
                }
            }
        }
    }

    // --- Menü für „/“ (Blöcke), [[ (Verweise) und @ (Erwähnungen) ---
    // Links die Einträge nach Gruppen (Pfeiltasten, Enter, Tippen filtert), rechts eine kleine Vorschau.
    Rectangle {
        id: befehlsMenue
        parent: ed.ueber
        z: 51
        readonly property point ort: {
            ed._lage;
            ed.version;
            if (ed._menueArt === "" || flaeche.length < 1)
                return Qt.point(0, 0);
            const r = flaeche.positionToRectangle(Math.min(flaeche.length, Math.max(1, ed._menueVon)));
            return flaeche.mapToItem(ed.ueber, r.x, r.y + r.height);
        }
        // Einträge samt Gruppenüberschriften: [{ kopf, text } | { punkt, i }]
        readonly property var zeilen: {
            const l = [];
            let g = null;
            ed._menuePunkte.forEach((p, i) => {
                if ((p.gruppe ?? "") !== "" && p.gruppe !== g) {
                    g = p.gruppe;
                    l.push({ kopf: true, text: g });
                }
                l.push({ kopf: false, punkt: p, i: i });
            });
            return l;
        }
        readonly property real zeileH: 44
        readonly property real kopfH: 28
        readonly property var gewaehlt: ed._menuePunkte[Math.min(ed._menueStelle, ed._menuePunkte.length - 1)] ?? null
        readonly property bool mitVorschau: ed._menueArt === "befehl" && (parent ? parent.width : 0) > 700
        readonly property real stelleY: {
            let y = 0;
            for (const z of zeilen) {
                if (!z.kopf && z.i === ed._menueStelle)
                    return y;
                y += z.kopf ? kopfH : zeileH;
            }
            return 0;
        }
        // Wird nur das Fenster kurz inaktiv (Eingabehilfe, Fokuswechsel), bleibt das Menü stehen
        visible: ed._menueArt !== "" && ed._menuePunkte.length > 0 && (flaeche.activeFocus || !(flaeche.Window.window?.active ?? true))
        // Unter die Zeile, wenn es passt; sonst dahin, wo mehr Platz ist (Höhe darauf begrenzt)
        readonly property real platzUnten: (parent ? parent.height : 0) - ort.y - 14
        readonly property real platzOben: ort.y - 38
        readonly property real hoeheVoll: Math.min(spalteM.implicitHeight + 16, 400)
        readonly property bool oben: platzUnten < hoeheVoll && platzOben > platzUnten
        x: Math.max(8, Math.min(ort.x - 8, (parent ? parent.width : 0) - width - 8))
        y: oben ? ort.y - height - 30 : ort.y + 6
        width: mitVorschau ? 560 : 320
        height: Math.min(hoeheVoll, Math.max(150, oben ? platzOben : platzUnten))
        radius: Math.min(14, Optik.rundung)
        color: Optik.dunkel ? Qt.tint(Rahmen.inhalt, Qt.rgba(1, 1, 1, 0.08)) : Rahmen.inhalt
        border.width: 1
        border.color: Optik.linie
        Flickable {
            id: rolleM
            x: 8
            y: 8
            width: befehlsMenue.mitVorschau ? 316 : parent.width - 16
            height: parent.height - 16
            contentHeight: spalteM.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            contentY: Math.max(0, Math.min(befehlsMenue.stelleY - height / 2 + befehlsMenue.zeileH / 2, contentHeight - height))
            Behavior on contentY {
                NumberAnimation {
                    duration: Bewegung.effekt
                }
            }
            Column {
                id: spalteM
                width: rolleM.width
                Schrift {
                    visible: befehlsMenue.zeilen.length > 0 && befehlsMenue.zeilen[0].kopf !== true
                    x: 8
                    height: visible ? 26 : 0
                    verticalAlignment: Text.AlignVCenter
                    text: ed._menueArt === "verweis" ? Sprache.t("Verweis auf Seite", "Link to page") : Sprache.t("Einfügen", "Insert")
                    leise: true
                    groesse: Optik.klein
                }
                Repeater {
                    model: befehlsMenue.zeilen
                    Item {
                        id: mz
                        required property var modelData
                        readonly property bool an: !modelData.kopf && modelData.i === ed._menueStelle
                        width: spalteM.width
                        height: modelData.kopf ? befehlsMenue.kopfH : befehlsMenue.zeileH
                        Schrift {
                            visible: mz.modelData.kopf
                            x: 8
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 5
                            text: mz.modelData.kopf ? mz.modelData.text : ""
                            leise: true
                            groesse: Optik.klein
                            font.weight: Font.DemiBold
                        }
                        Rectangle {
                            visible: !mz.modelData.kopf
                            anchors.fill: parent
                            radius: 8
                            color: mz.an ? Optik.beruehrt : "transparent"
                            Rectangle {
                                x: 6
                                anchors.verticalCenter: parent.verticalCenter
                                width: 32
                                height: 32
                                radius: 8
                                color: Qt.alpha(Optik.text, Optik.dunkel ? 0.07 : 0.05)
                                border.width: 1
                                border.color: Optik.linie
                                Symbol {
                                    anchors.centerIn: parent
                                    name: mz.modelData.kopf ? "" : mz.modelData.punkt.symbol
                                    groesse: 18
                                    color: Optik.text
                                }
                            }
                            Column {
                                x: 48
                                width: parent.width - 56
                                anchors.verticalCenter: parent.verticalCenter
                                Schrift {
                                    width: parent.width
                                    text: mz.modelData.kopf ? "" : mz.modelData.punkt.text
                                    font.weight: Font.Medium
                                }
                                Schrift {
                                    visible: text !== ""
                                    width: parent.width
                                    text: mz.modelData.kopf ? "" : (mz.modelData.punkt.info ?? "")
                                    leise: true
                                    groesse: Optik.klein
                                }
                            }
                            MouseArea {
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onEntered: ed._menueStelle = mz.modelData.i
                                onClicked: ed._waehle(mz.modelData.punkt)
                            }
                        }
                    }
                }
            }
        }
        // Vorschau des gewählten Blocks
        Rectangle {
            visible: befehlsMenue.mitVorschau
            x: rolleM.x + rolleM.width + 8
            y: 8
            width: parent.width - x - 8
            height: parent.height - 16
            radius: 10
            color: Qt.alpha(Optik.text, Optik.dunkel ? 0.04 : 0.03)
            Column {
                x: 14
                y: 14
                width: parent.width - 28
                spacing: 8
                Schrift {
                    text: Sprache.t("Vorschau", "Preview")
                    leise: true
                    groesse: Optik.klein
                    font.weight: Font.DemiBold
                }
                Schrift {
                    width: parent.width
                    text: befehlsMenue.gewaehlt ? befehlsMenue.gewaehlt.text : ""
                    font.weight: Font.DemiBold
                    wrapMode: Text.Wrap
                }
                Rectangle {
                    width: parent.width
                    height: vorschauText.implicitHeight + 20
                    radius: 8
                    color: Rahmen.inhalt
                    border.width: 1
                    border.color: Optik.linie
                    Text {
                        id: vorschauText
                        x: 10
                        y: 10
                        width: parent.width - 20
                        readonly property string roh: befehlsMenue.gewaehlt ? String(befehlsMenue.gewaehlt.bsp ?? "") : ""
                        text: E.vorschauHtml(roh)
                        color: Optik.text
                        font.family: /[│─┼]|```/.test(roh) ? Optik.schriftFest : Optik.schrift
                        font.pixelSize: Optik.klein + 1
                        wrapMode: Text.Wrap
                        maximumLineCount: 12
                        elide: Text.ElideRight
                        textFormat: Text.StyledText
                    }
                }
                Schrift {
                    width: parent.width
                    visible: text !== ""
                    text: befehlsMenue.gewaehlt ? (befehlsMenue.gewaehlt.info ?? "") : ""
                    leise: true
                    groesse: Optik.klein
                    wrapMode: Text.Wrap
                }
            }
        }
    }
}
