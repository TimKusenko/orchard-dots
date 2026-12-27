pragma Singleton

import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Verbindung der App „Alltag“ zu ihren Helfern (orchard-alltag, orchard-kalender). Aufrufe laufen nacheinander:
// ein neuer bricht nie einen ab, der gerade speichert. Nach jeder Änderung zählt `stand` hoch, sichtbare Seiten laden neu.
Singleton {
    id: wurzel

    property int stand: 0
    property string meldung: ""
    property bool meldungGut: true
    property var _schlange: []
    property var _jetzt: null
    property var _antwort: null
    signal oeffne(string seite)
    // Projekte (= Erinnerungslisten des Kalenders) für Auswahl und Filter; eine Seite setzt projekt, um gefiltert zu zeigen.
    property var projekte: []
    property string projekt: ""
    function ladeProjekte() {
        hole("alltag", "projekte", {}, o => wurzel.projekte = o.projekte ?? []);
    }
    function projektVon(id) {
        return projekte.find(p => p.id === id) ?? null;
    }

    // Ein Aufruf: helfer "alltag" oder "kalender", befehl, auftrag (Objekt), dann(antwort).
    function hole(helfer, befehl, auftrag, dann) {
        _rein({ helfer: helfer, befehl: befehl, auftrag: auftrag, dann: dann, schreibt: false });
    }
    function tue(helfer, befehl, auftrag, dann) {
        _rein({ helfer: helfer, befehl: befehl, auftrag: auftrag, dann: dann, schreibt: true });
    }
    function melde(text, gut) {
        meldungGut = gut === true;
        meldung = text;
        meldungWeg.restart();
    }

    // ── Anzeige ──
    function iso(d) {
        return Qt.formatDate(d, "yyyy-MM-dd");
    }
    function ausIso(s) {
        return new Date(Number(s.slice(0, 4)), Number(s.slice(5, 7)) - 1, Number(s.slice(8, 10)));
    }
    function uhrzeit(isoZeit) {
        return isoZeit && isoZeit.length >= 16 ? isoZeit.slice(11, 16) : "";
    }
    function tagName(s) {
        const heute = iso(new Date());
        const morgen = iso(new Date(Date.now() + 86400000));
        const gestern = iso(new Date(Date.now() - 86400000));
        if (s === heute)
            return Sprache.t("Heute", "Today");
        if (s === morgen)
            return Sprache.t("Morgen", "Tomorrow");
        if (s === gestern)
            return Sprache.t("Gestern", "Yesterday");
        return ausIso(s).toLocaleDateString(Qt.locale(Sprache.deutsch ? "de_DE" : "en_GB"), Sprache.deutsch ? "ddd, d. MMM" : "ddd, d MMM");
    }
    // „24.12.2026“, „24.12.“, „2026-12-24“ → ISO; leer → ""; unlesbar → null.
    function leseDatum(text) {
        const t = String(text).trim();
        if (t === "")
            return "";
        let m = /^(\d{4})-(\d{1,2})-(\d{1,2})$/.exec(t);
        if (m)
            return _gueltig(+m[1], +m[2], +m[3]);
        m = /^(\d{1,2})\.(\d{1,2})\.(\d{2,4})?$/.exec(t);
        if (m) {
            let j = m[3] ? +m[3] : new Date().getFullYear();
            if (j < 100)
                j += 2000;
            return _gueltig(j, +m[2], +m[1]);
        }
        return null;
    }
    function _gueltig(j, mo, t) {
        const d = new Date(j, mo - 1, t);
        return d.getFullYear() === j && d.getMonth() === mo - 1 && d.getDate() === t ? iso(d) : null;
    }
    function datumKurz(s) {
        return s ? ausIso(s).toLocaleDateString(Qt.locale(Sprache.deutsch ? "de_DE" : "en_GB"), Sprache.deutsch ? "d.M.yyyy" : "d/M/yyyy") : "";
    }
    function zahl(n, stellen) {
        return Number(n).toLocaleString(Qt.locale(Sprache.deutsch ? "de_DE" : "en_GB"), "f", stellen ?? 0);
    }

    function _befehl(a) {
        return [a.helfer === "kalender" ? "orchard-kalender" : "orchard-alltag", a.befehl, "-"];
    }
    function _rein(a) {
        _schlange.push(a);
        _weiter();
    }
    function _weiter() {
        if (_jetzt !== null || _schlange.length === 0)
            return;
        _jetzt = _schlange.shift();
        _antwort = null;
        ruf.rufe(_befehl(_jetzt), JSON.stringify(_jetzt.auftrag ?? {}));
    }
    function _ende(code, text) {
        const a = _jetzt, o = _antwort;
        _jetzt = null;
        _antwort = null;
        if (code === 0 && o) {
            if (a.schreibt)
                stand++;
            if (a.dann)
                a.dann(o);
        } else
            melde(text !== "" ? text : Sprache.t("Das hat nicht geklappt.", "That did not work."), false);
        _weiter();
    }
    // ── Gesundheit: Import mit Fortschritt (eigener Ruf, damit Kalender & Co. währenddessen weiter gehen) ──
    property bool importLaeuft: importRuf.laeuft
    property real importAnteil: 0
    property string importSchritt: ""
    property var _importErgebnis: null
    function importiere(pfad) {
        if (importRuf.laeuft)
            return;
        importAnteil = 0;
        importSchritt = Sprache.t("Wird geöffnet …", "Opening …");
        _importErgebnis = null;
        importRuf.rufe(["orchard-alltag", "importiere", "-"], JSON.stringify({ pfad: String(pfad).replace(/^file:\/\//, "") }));
    }
    function importAbbrechen() {
        importRuf.abbrechen();
        melde(Sprache.t("Import abgebrochen – es wurde nichts übernommen.", "Import cancelled – nothing was imported."), false);
    }
    Ruf {
        id: importRuf
        onZeile: o => {
            if (o.fortschritt !== undefined) {
                wurzel.importAnteil = o.fortschritt;
                wurzel.importSchritt = o.schritt ?? "";
            } else
                wurzel._importErgebnis = o;
        }
        onFertig: (code, text) => {
            const o = wurzel._importErgebnis;
            if (code === 0 && o?.ok) {
                wurzel.stand++;
                wurzel.melde(Sprache.t("%1: %2 Tage und %3 Trainings übernommen", "%1: %2 days and %3 workouts imported").arg(o.name).arg(o.tage).arg(o.trainings) + (o.warnung ? " – " + o.warnung : ""), !o.warnung);
            } else if (code !== 143 && code !== 15 && text !== "")
                wurzel.melde(text, false);
        }
    }

    // ── Strava: Abgleich im Hintergrund (still: nur wenn fällig, ohne Meldung, wenn nichts neu ist) ──
    property bool stravaLaeuft: stravaRuf.laeuft
    property var _stravaErgebnis: null
    property bool _stravaStill: true
    function stravaAbgleich(still) {
        if (stravaRuf.laeuft || (still && Einstellungen.wert("alltag.stravaAuto", true) !== true))
            return;
        _stravaStill = still === true;
        _stravaErgebnis = null;
        stravaRuf.rufe(["orchard-alltag", "strava_abgleich", "-"], JSON.stringify(still ? { wennFaellig: true } : {}));
    }
    Ruf {
        id: stravaRuf
        onZeile: o => {
            if (o.fortschritt === undefined)
                wurzel._stravaErgebnis = o;
        }
        onFertig: (code, text) => {
            const o = wurzel._stravaErgebnis;
            if (code === 0 && o?.ok) {
                if (!o.uebersprungen)
                    wurzel.stand++;
                if (!wurzel._stravaStill || (o.neu ?? 0) > 0)
                    wurzel.melde(Sprache.t("Strava: %1 Trainings abgeglichen", "Strava: %1 workouts synced").arg(o.neu ?? 0), true);
            } else if (!wurzel._stravaStill && text !== "")
                wurzel.melde(text, false);
        }
    }

    Ruf {
        id: ruf
        reihe: true
        onZeile: o => wurzel._antwort = o
        onFertig: (code, text) => wurzel._ende(code, text)
    }
    Timer {
        id: meldungWeg
        interval: 4500
        onTriggered: wurzel.meldung = ""
    }
}
