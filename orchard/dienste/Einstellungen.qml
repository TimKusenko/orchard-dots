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
    property var _offen: [] // geändert, aber noch nicht gespeichert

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
        if (eig !== undefined && (vor === undefined || (typeof eig === typeof vor && (eig !== null || vor === null) && Array.isArray(eig) === Array.isArray(vor))))
            return eig;
        return vor !== undefined ? vor : ersatz;
    }

    function setze(name, neu) {
        _aendere(name, neu);
    }
    // Ein Wert („leiste.hoehe") oder eine ganze Gruppe („leiste") zurück auf die Vorgabe.
    function zuruecksetzen(name) {
        _aendere(name, undefined);
    }
    function _aendere(name, neu) {
        _offen.push([name, neu]);
        eigene = _mit(eigene, [[name, neu]]);
        speichern.restart();
    }
    // Kopie des Baums mit den Änderungen; undefined entfernt.
    function _mit(baum, aenderungen) {
        const kopie = JSON.parse(JSON.stringify(baum));
        for (const [name, neu] of aenderungen) {
            const teile = name.split(".");
            const letzter = teile.pop();
            let k = kopie;
            for (const t of teile) {
                if (k[t] === null || typeof k[t] !== "object" || Array.isArray(k[t])) {
                    if (neu === undefined) {
                        k = null;
                        break;
                    }
                    k[t] = {};
                }
                k = k[t];
            }
            if (k === null)
                continue;
            if (neu === undefined)
                delete k[letzter];
            else
                k[letzter] = neu;
        }
        return kopie;
    }

    function _lies(text) {
        if (text === _zuletzt)
            return;
        // Eine eigene, noch nicht gespeicherte Änderung hat Vorrang.
        if (_offen.length > 0)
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
            // Orchards Programme schreiben dieselbe Datei: frisch lesen und nur das Eigene einmischen.
            datei.reload();
            try {
                const jetzt = JSON.parse(datei.text());
                if (jetzt !== null && typeof jetzt === "object" && !Array.isArray(jetzt))
                    wurzel.eigene = wurzel._mit(jetzt, wurzel._offen);
            } catch (e) {} // keine oder kaputte Datei: der Stand im Speicher gilt
            wurzel._offen = [];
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
