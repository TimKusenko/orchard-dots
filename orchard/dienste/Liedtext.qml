pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.bausteine

// Liedtext zum gerade gezeigten Lied. Quellen der Reihe nach: selbst gewählte Datei, .lrc neben dem Lied,
// Zwischenspeicher, lrclib.net – das Netz nur, wenn man es ausdrücklich eingeschaltet hat.
// zeilen: [[sekunden, text], …]; synchron = mit Zeitmarken (sonst sekunden = -1).
Singleton {
    id: wurzel

    readonly property bool netz: Einstellungen.wert("musik.liedtextNetz", false) === true
    readonly property real versatz: Einstellungen.wert("musik.liedtextVersatz", 0) // Sekunden, + = Text früher
    property var lied: ({}) // titel, kuenstler, album, laenge, datei
    property var zeilen: []
    property bool synchron: false
    property string quelle: "" // eigene, datei, puffer, netz
    property bool sucht: false
    property bool nichtGefunden: false // auch im Netz nichts
    property bool netzFehler: false
    property var dateien: [] // gefundene .lrc zum Wählen
    property bool suchtDateien: false
    property string _schluessel: ""

    function _key(l) {
        return [l.kuenstler, l.titel, l.datei].map(x => String(x ?? "").trim().toLowerCase()).join("\n");
    }
    // Neues Lied: nur fragen, wenn es wirklich ein anderes ist.
    function zeige(l, erzwingen) {
        const k = _key(l);
        if (k === _schluessel && !erzwingen)
            return;
        _schluessel = k;
        lied = l;
        zeilen = [];
        synchron = false;
        quelle = "";
        nichtGefunden = false;
        netzFehler = false;
        if (String(l.titel ?? "").trim() === "")
            return;
        _frage({});
    }
    function _frage(extra) {
        sucht = true;
        ruf.rufe(["orchard-klang", "liedtext"], JSON.stringify(Object.assign({
            titel: lied.titel ?? "",
            kuenstler: lied.kuenstler ?? "",
            album: lied.album ?? "",
            laenge: lied.laenge ?? 0,
            datei: lied.datei ?? "",
            netz: netz
        }, extra)));
    }
    function waehleDatei(pfad) {
        _frage({ eigene: pfad });
    }
    function erlaubeNetz(an) {
        Einstellungen.setze("musik.liedtextNetz", an === true);
        if (an && zeilen.length === 0 && String(lied.titel ?? "") !== "") {
            sucht = true;
            ruf.rufe(["orchard-klang", "liedtext"], JSON.stringify({ titel: lied.titel, kuenstler: lied.kuenstler ?? "", album: lied.album ?? "", laenge: lied.laenge ?? 0, datei: lied.datei ?? "", netz: true }));
        }
    }
    function verschiebe(schritt) {
        Einstellungen.setze("musik.liedtextVersatz", Math.round((versatz + schritt) * 4) / 4);
    }
    function sucheDateien() {
        dateien = [];
        suchtDateien = true;
        liste.rufe(["orchard-klang", "lrc-dateien"]);
    }
    // Index der Zeile, die bei sekunden gerade dran ist (-1: noch keine).
    function stelle(sekunden) {
        if (!synchron)
            return -1;
        const t = sekunden + versatz;
        let lo = 0, hi = zeilen.length - 1, r = -1;
        while (lo <= hi) {
            const m = (lo + hi) >> 1;
            if (zeilen[m][0] <= t) {
                r = m;
                lo = m + 1;
            } else
                hi = m - 1;
        }
        return r;
    }

    Ruf {
        id: ruf
        onZeile: o => {
            wurzel.zeilen = o.zeilen ?? [];
            wurzel.synchron = o.synchron === true;
            wurzel.quelle = o.quelle ?? "";
            wurzel.nichtGefunden = o.nichtGefunden === true;
            wurzel.netzFehler = o.netzFehler === true;
        }
        onFertig: wurzel.sucht = false
    }
    Ruf {
        id: liste
        onZeile: o => {
            if (wurzel.dateien.length < 400)
                wurzel.dateien = wurzel.dateien.concat([o]);
        }
        onFertig: wurzel.suchtDateien = false
    }
}
