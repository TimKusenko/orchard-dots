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
