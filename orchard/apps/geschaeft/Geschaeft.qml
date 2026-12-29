pragma Singleton

import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Verbindung zu orchard-geschaeft. Aufrufe laufen nacheinander: Ein neuer bricht nie einen ab, der gerade speichert.
Singleton {
    id: wurzel

    readonly property bool an: Einstellungen.wert("geschaeft.an", false) === true
    property int stand: 0 // zählt nach jeder Änderung hoch; die Seiten laden dann neu
    property bool schreibt: false
    property string meldung: ""
    property bool meldungGut: true
    property Item rueckfrage: null
    property var _schlange: []
    property var _jetzt: null
    property var _antwort: null
    signal oeffne(string seite, int id)
    signal neu(string seite, int kunde)

    function befehl(name) {
        return ["orchard-geschaeft", "--vorlagen", Quickshell.shellPath("vorlagen"), name];
    }
    // Nur lesen.
    function hole(name, daten, dann) {
        _rein({ name: name, daten: daten, dann: dann, schreibt: false });
    }
    // Ändern: danach laden alle sichtbaren Seiten neu.
    function tue(name, daten, dann) {
        _rein({ name: name, daten: daten, dann: dann, schreibt: true });
    }
    function melde(text, gut) {
        meldungGut = gut === true;
        meldung = text;
    }
    function frage(titel, text, knopf, gefahr, dann) {
        rueckfrage.frage(titel, text, knopf, gefahr, dann);
    }

    // Immer deutsch geschrieben, auch auf Englisch: So steht es auf den Belegen, und so wird es eingegeben.
    function geld(cent) {
        return (cent < 0 ? "−" : "") + (Math.abs(cent) / 100).toLocaleString(Qt.locale("de_DE"), "f", 2) + " €";
    }
    function feldbetrag(cent) {
        return (cent / 100).toFixed(2).replace(".", ",");
    }
    function tag(iso) {
        return iso ? iso.slice(8, 10) + "." + iso.slice(5, 7) + "." + iso.slice(0, 4) : "";
    }
    function heute() {
        return Qt.formatDate(new Date(), "dd.MM.yyyy");
    }
    function ueberfaelligSeit(tage) {
        return tage === 1 ? Sprache.t("seit 1 Tag überfällig", "1 day overdue") : Sprache.t("seit %1 Tagen überfällig", "%1 days overdue").arg(tage);
    }
    function mahnName(stufe) {
        return stufe === 1 ? Sprache.t("Zahlungserinnerung", "Payment reminder") : stufe === 2 ? Sprache.t("1. Mahnung", "1st reminder") : Sprache.t("2. Mahnung", "2nd reminder");
    }
    // Minuten als „1:05 Std.“ – so liest man Arbeitszeit am schnellsten.
    function dauer(min) {
        const m = Math.max(0, Math.round(min));
        return Math.floor(m / 60) + ":" + String(m % 60).padStart(2, "0") + " " + Sprache.t("Std.", "h");
    }
    // „Bäckerei Sonnenschein“ → „BS“: Kennzeichen ohne Bild.
    function initialen(name) {
        const w = String(name ?? "").replace(/[^0-9A-Za-zÀ-ž\s-]/g, "").split(/[\s-]+/).filter(x => x !== "");
        return ((w[0]?.[0] ?? "") + (w.length > 1 ? w[1][0] : (w[0]?.[1] ?? ""))).toUpperCase();
    }
    readonly property var _namen: ({
            entwurf: ["Entwurf", "Draft"],
            offen: ["Offen", "Open"],
            teilbezahlt: ["Teilbezahlt", "Partly paid"],
            ueberfaellig: ["Überfällig", "Overdue"],
            bezahlt: ["Bezahlt", "Paid"],
            storniert: ["Storniert", "Cancelled"],
            storno: ["Storno", "Cancellation"],
            angenommen: ["Angenommen", "Accepted"],
            abgelehnt: ["Abgelehnt", "Declined"],
            abgelaufen: ["Abgelaufen", "Expired"],
            laeuft: ["Läuft", "Running"],
            ok: ["Erfolgreich", "Successful"],
            ungeprueft: ["Ohne Prüfung", "Not checked"],
            sicherung_fehler: ["Sicherung gescheitert", "Backup failed"],
            update_fehler: ["Update gescheitert", "Update failed"],
            pruefung_fehler: ["Prüfung gescheitert", "Check failed"],
            rueckweg_fehler: ["Rückweg gescheitert", "Rollback failed"],
            unklar: ["Unklar, bitte prüfen", "Unclear, please check"],
            sicherung: ["Sicherung", "Backup"],
            aktualisierung: ["Update", "Update"],
            pruefung: ["Prüfung", "Check"],
            webseite: ["Webseite", "Website"],
            rueckweg: ["Rückweg", "Rollback"],
            wartung: ["Wartung", "Maintenance"],
            rechnung: ["Rechnung", "Invoice"],
            angebot: ["Angebot", "Quote"],
            gemahnt: ["Gemahnt", "Reminded"]
        })
    function name(z) {
        const n = _namen[z];
        return n ? (Sprache.deutsch ? n[0] : n[1]) : z;
    }
    function farbe(z) {
        if (z === "ueberfaellig" || z === "unklar" || z.endsWith("_fehler"))
            return Optik.warnung;
        return ["bezahlt", "angenommen", "ok"].indexOf(z) >= 0 ? Optik.gut : ["offen", "teilbezahlt", "laeuft"].indexOf(z) >= 0 ? Optik.akzent : Optik.leise;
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
        schreibt = _jetzt.schreibt;
        ruf.rufe(befehl(_jetzt.name), JSON.stringify(_jetzt.daten ?? {}));
    }
    function _ende(code, text) {
        const a = _jetzt, o = _antwort;
        _jetzt = null;
        _antwort = null;
        schreibt = false;
        if (code === 0 && o) {
            if (a.schreibt) {
                meldung = "";
                stand++;
            }
            if (a.dann)
                a.dann(o);
        } else
            melde(text !== "" ? text : Sprache.t("Das hat nicht geklappt.", "That did not work."), false);
        _weiter();
    }

    Ruf {
        id: ruf
        onZeile: o => wurzel._antwort = o
        onFertig: (code, text) => wurzel._ende(code, text)
        // Lässt sich der Helfer gar nicht starten, kommt kein „fertig".
        onLaeuftChanged: if (!laeuft)
            Qt.callLater(wurzel._pruefe, wurzel._jetzt)
    }
    function _pruefe(a) {
        if (a !== null && a === _jetzt && !ruf.laeuft)
            _ende(1, Sprache.t("orchard-geschaeft fehlt. Bitte Orchard neu installieren.", "orchard-geschaeft is missing. Please reinstall Orchard."));
    }
}
