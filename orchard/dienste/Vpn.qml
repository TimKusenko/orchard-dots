pragma Singleton

import QtQuick
import Quickshell
import qs.bausteine

// VPN-Verbindungen über NetworkManager (bin/orchard-vpn). Kein Dauerprozess, kein Takt:
// gelesen wird nur, wenn eine Ansicht offen ist (lies()) und nach jedem Schalten.
Singleton {
    id: wurzel

    property var verbindungen: []
    property var zusaetze: ({})
    property bool gelesen: false
    property bool nmDa: true
    property string meldung: ""
    property string fehlt: "" // Paket, das für die letzte Aktion fehlte (z. B. networkmanager-openvpn)
    property string passwortFuer: "" // uuid, für die ein Passwort gebraucht wird
    property string schaltet: "" // uuid, die gerade an- oder ausgeht
    property string fehlerFeld: "" // Feld im Formular „WireGuard von Hand“, das nicht passt
    signal angelegt(string uuid)

    readonly property var aktive: verbindungen.filter(v => v.aktiv)
    readonly property bool aktiv: aktive.length > 0
    readonly property bool beschaeftigt: schaltet !== "" || _aendern.laeuft

    function lies() {
        _liste.rufe(["orchard-vpn", "liste", "-"], "{}");
    }
    function schalte(v, an, passwort) {
        if (!v || schaltet !== "")
            return;
        meldung = "";
        schaltet = v.uuid;
        const auftrag = { uuid: v.uuid };
        if (an && passwort)
            auftrag.passwort = passwort;
        _schalten.rufe(["orchard-vpn", an ? "an" : "aus", "-"], JSON.stringify(auftrag));
    }
    // Kachel: ist etwas an, alles aus; sonst die zuletzt benutzte (oder erste) Verbindung an.
    function umschalten() {
        if (aktiv) {
            schalte(aktive[0], false);
            return;
        }
        const letzte = Einstellungen.wert("vpn.letzte", "");
        schalte(verbindungen.find(v => v.uuid === letzte) ?? verbindungen[0], true);
    }
    function importiere(datei) {
        meldung = "";
        fehlt = "";
        _aendern.rufe(["orchard-vpn", "importiere", "-"], JSON.stringify({ datei: datei }));
    }
    function neu(angaben) {
        meldung = "";
        fehlerFeld = "";
        _aendern.rufe(["orchard-vpn", "neu", "-"], JSON.stringify(angaben));
    }
    function loesche(v) {
        meldung = "";
        _aendern.rufe(["orchard-vpn", "loesche", "-"], JSON.stringify({ uuid: v.uuid }));
    }

    Ruf {
        id: _liste
        onZeile: o => {
            if (!o.fertig)
                return;
            wurzel.verbindungen = o.verbindungen ?? [];
            wurzel.zusaetze = o.zusaetze ?? {};
            wurzel.nmDa = o.nm !== false;
            wurzel.gelesen = true;
        }
        onFertig: (code, m) => {
            wurzel.gelesen = true;
            if (code !== 0 && m !== "")
                wurzel.meldung = m;
        }
    }
    Ruf {
        id: _schalten
        onZeile: o => {
            if (o.hinweis && o.passwort)
                wurzel.passwortFuer = o.uuid ?? "";
            else if (o.fertig && o.aktiv) {
                wurzel.passwortFuer = "";
                Einstellungen.setze("vpn.letzte", o.uuid);
            }
        }
        onFertig: (code, m) => {
            wurzel.schaltet = "";
            if (code !== 0 && m !== "")
                wurzel.meldung = m;
            wurzel.lies();
        }
    }
    Ruf {
        id: _aendern
        reihe: true
        onZeile: o => {
            if (o.hinweis) {
                wurzel.fehlt = o.fehlt ?? "";
                wurzel.fehlerFeld = o.feld ?? "";
            } else if (o.fertig && o.uuid && !o.weg)
                wurzel.angelegt(o.uuid);
        }
        onFertig: (code, m) => {
            if (code !== 0 && m !== "")
                wurzel.meldung = m;
            wurzel.lies();
        }
    }
}
