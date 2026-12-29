import QtQuick
import Quickshell
import Quickshell.Io

// Favoriten und eigene Alben: eine kleine JSON-Datei mit Pfaden. Die Bilder selbst bleiben, wo sie sind;
// ein Album ist nur eine Liste, Löschen eines Albums löscht kein Bild.
// { "favoriten": ["/pfad/a.jpg", …], "alben": [{ "name": "Urlaub", "bilder": [ … ] }] }
Item {
    id: wurzel

    property var favoriten: ({}) // Pfad → true
    property var alben: [] // [{ name, bilder }]
    readonly property string ordner: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/orchard/fotos"

    function favorit(p) {
        return favoriten[p] === true;
    }
    // Mehrere auf einmal: sind alle schon Favoriten, werden sie es nicht mehr, sonst alle.
    function umschalten(pfade) {
        const f = Object.assign({}, favoriten), alleSchon = pfade.every(p => f[p] === true);
        for (const p of pfade) {
            if (alleSchon)
                delete f[p];
            else
                f[p] = true;
        }
        favoriten = f;
        _speichern();
        return !alleSchon;
    }
    function album(name) {
        return alben.find(a => a.name === name) ?? null;
    }
    function freierName(basis) {
        let n = basis, i = 2;
        while (album(n))
            n = basis + " " + i++;
        return n;
    }
    function neuesAlbum(name, pfade) {
        const n = freierName(name.trim() || "Album");
        alben = alben.concat([{ name: n, bilder: (pfade ?? []).slice() }]);
        _speichern();
        return n;
    }
    function dazu(name, pfade) {
        alben = alben.map(a => a.name !== name ? a : { name: a.name, bilder: a.bilder.concat(pfade.filter(p => a.bilder.indexOf(p) < 0)) });
        _speichern();
    }
    function heraus(name, pfade) {
        alben = alben.map(a => a.name !== name ? a : { name: a.name, bilder: a.bilder.filter(p => pfade.indexOf(p) < 0) });
        _speichern();
    }
    function umbenennen(alt, neu) {
        neu = neu.trim();
        if (neu === "" || neu === alt || album(neu))
            return false;
        alben = alben.map(a => a.name !== alt ? a : { name: neu, bilder: a.bilder });
        _speichern();
        return true;
    }
    function loeschen(name) {
        alben = alben.filter(a => a.name !== name);
        _speichern();
    }
    // Ein Bild hat einen neuen Namen: Favorit und Alben ziehen mit.
    function umziehen(alt, neu) {
        if (favoriten[alt] === true) {
            const f = Object.assign({}, favoriten);
            delete f[alt];
            f[neu] = true;
            favoriten = f;
        }
        alben = alben.map(a => ({ name: a.name, bilder: a.bilder.map(p => p === alt ? neu : p) }));
        _speichern();
    }
    // Ein Bild ist weg (Papierkorb): überall vergessen.
    function vergiss(pfade) {
        const f = Object.assign({}, favoriten);
        for (const p of pfade)
            delete f[p];
        favoriten = f;
        alben = alben.map(a => ({ name: a.name, bilder: a.bilder.filter(p => pfade.indexOf(p) < 0) }));
        _speichern();
    }

    function _lies(t) {
        try {
            const o = JSON.parse(t || "{}");
            const f = {};
            for (const p of Array.isArray(o.favoriten) ? o.favoriten : [])
                if (typeof p === "string")
                    f[p] = true;
            favoriten = f;
            alben = (Array.isArray(o.alben) ? o.alben : []).filter(a => a && typeof a.name === "string").map(a => ({ name: a.name, bilder: (Array.isArray(a.bilder) ? a.bilder : []).filter(p => typeof p === "string") }));
        } catch (e) {
            console.warn("fotos/sammlung.json ist ungültig, bleibt unangetastet");
            _kaputt = true;
        }
    }
    property bool _kaputt: false
    function _speichern() {
        if (_kaputt) // nichts überschreiben, was jemand vielleicht noch retten will
            Quickshell.execDetached(["cp", "-n", ablage.path, ablage.path + ".kaputt"]);
        _kaputt = false;
        schreiben.restart();
    }
    Timer {
        id: schreiben
        interval: 200
        onTriggered: ablage.setText(JSON.stringify({ favoriten: Object.keys(wurzel.favoriten), alben: wurzel.alben }, null, 1) + "\n")
    }
    Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", ordner])
    FileView {
        id: ablage
        path: wurzel.ordner + "/sammlung.json"
        blockLoading: true
        atomicWrites: true
        printErrors: false
        Component.onCompleted: wurzel._lies(text() || "")
    }
}
