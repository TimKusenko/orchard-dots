pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Alle Einstellungen. standard.json liefert die Vorgaben, einstellungen.json nur das,
// was der Nutzer geändert hat. Ist die Datei kaputt, gilt der letzte gute Stand weiter.
Singleton {
    id: wurzel

    readonly property string ordner: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/orchard"
    readonly property string zustandOrdner: (Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state") + "/orchard"
    readonly property string pfad: ordner + "/einstellungen.json"
    property var vorgaben: ({})
    property var eigene: ({})
    property string fehler: ""
    property bool bereit: false
    property string _zuletzt: ""

    function _hole(baum, teile) {
        let k = baum;
        for (const t of teile) {
            if (k === null || typeof k !== "object" || !Object.prototype.hasOwnProperty.call(k, t))
                return undefined;
            k = k[t];
        }
        return k;
    }

    // Wert mit gleichem Typ wie die Vorgabe; ein falscher Typ in der Datei fällt auf die Vorgabe zurück.
    function wert(name, ersatz) {
        const teile = name.split(".");
        const vor = _hole(vorgaben, teile);
        const eig = _hole(eigene, teile);
        if (eig !== undefined && (vor === undefined || (typeof eig === typeof vor && Array.isArray(eig) === Array.isArray(vor))))
            return eig;
        return vor !== undefined ? vor : ersatz;
    }

    function setze(name, neu) {
        const teile = name.split(".");
        const kopie = JSON.parse(JSON.stringify(eigene));
        let k = kopie;
        for (let i = 0; i < teile.length - 1; i++) {
            if (k[teile[i]] === null || typeof k[teile[i]] !== "object" || Array.isArray(k[teile[i]]))
                k[teile[i]] = {};
            k = k[teile[i]];
        }
        k[teile[teile.length - 1]] = neu;
        eigene = kopie;
        speichern.restart();
    }

    // Ein Wert („leiste.hoehe") oder eine ganze Gruppe („leiste") zurück auf die Vorgabe.
    function zuruecksetzen(name) {
        const teile = name.split(".");
        const kopie = JSON.parse(JSON.stringify(eigene));
        const eltern = teile.length > 1 ? _hole(kopie, teile.slice(0, -1)) : kopie;
        if (eltern && typeof eltern === "object")
            delete eltern[teile[teile.length - 1]];
        eigene = kopie;
        speichern.restart();
    }

    function _lies(text) {
        if (text === _zuletzt)
            return;
        // Eine eigene, noch nicht gespeicherte Änderung hat Vorrang.
        if (speichern.running)
            return;
        try {
            const neu = text.trim() === "" ? {} : JSON.parse(text);
            if (neu === null || typeof neu !== "object" || Array.isArray(neu))
                throw new Error("kein Objekt");
            eigene = neu;
            _zuletzt = text;
            fehler = "";
        } catch (e) {
            fehler = String(e.message || e);
            console.warn("einstellungen.json ist ungültig, letzter guter Stand gilt weiter:", fehler);
        }
    }

    Timer {
        id: speichern
        interval: 250
        onTriggered: {
            // Eine kaputte Datei nicht überschreiben, sondern daneben aufheben.
            if (wurzel.fehler !== "")
                Quickshell.execDetached(["cp", "-n", wurzel.pfad, wurzel.pfad + ".kaputt-" + Date.now()]);
            wurzel.fehler = "";
            wurzel._zuletzt = JSON.stringify(wurzel.eigene, null, 2) + "\n";
            datei.setText(wurzel._zuletzt);
        }
    }

    FileView {
        path: Quickshell.shellPath("standard.json")
        blockLoading: true
        Component.onCompleted: wurzel.vorgaben = JSON.parse(text())
    }

    FileView {
        id: datei
        path: wurzel.pfad
        blockLoading: true
        atomicWrites: true
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: wurzel._lies(text())
        onSaveFailed: console.warn("Einstellungen lassen sich nicht speichern:", wurzel.pfad)
        Component.onCompleted: {
            wurzel._lies(text() || "");
            wurzel.bereit = true;
        }
    }
}
