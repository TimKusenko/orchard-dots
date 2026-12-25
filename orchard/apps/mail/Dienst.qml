import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste

// Verbindung zu „orchard-mail dienst“: läuft, solange die App offen ist (hält IMAP-Verbindungen und IDLE),
// endet mit ihr. frage(befehl, daten, beiZeile, beiEnde): beiZeile(o) für jede Antwort, beiEnde(fehler) zum Schluss.
// Geheimes (Passwörter) geht nur über stdin, nie als Argument.
Scope {
    id: wurzel

    property bool bereit: false
    property int _n: 0
    property var _offen: ({})
    property var _warten: [] // Aufträge, bevor der Helfer bereit ist
    signal ereignis(var o)

    function frage(befehl, daten, beiZeile, beiEnde) {
        _n += 1;
        _offen[_n] = { zeile: beiZeile ?? null, ende: beiEnde ?? null, fehler: "" };
        const z = JSON.stringify(Object.assign({}, daten ?? {}, { n: _n, befehl: befehl })) + "\n";
        if (bereit)
            prozess.write(z);
        else
            _warten = _warten.concat([z]);
        return _n;
    }
    function sage(befehl, daten) {
        const z = JSON.stringify(Object.assign({}, daten ?? {}, { befehl: befehl })) + "\n";
        if (bereit)
            prozess.write(z);
    }

    Process {
        id: prozess
        command: ["orchard-mail", "dienst"]
        running: true
        stdinEnabled: true
        environment: ({
                ORCHARD_LANG: Sprache.deutsch ? "de" : "en"
            })
        stdout: SplitParser {
            onRead: z => {
                if (z.trim() === "")
                    return;
                let o;
                try {
                    o = JSON.parse(z);
                } catch (e) {
                    return;
                }
                if (o.ereignis === "bereit") {
                    wurzel.bereit = true;
                    for (const w of wurzel._warten)
                        prozess.write(w);
                    wurzel._warten = [];
                    wurzel.ereignis(o);
                    return;
                }
                if (o.n === undefined || o.n === null) {
                    if (o.ereignis)
                        wurzel.ereignis(o);
                    return;
                }
                const a = wurzel._offen[o.n];
                if (!a)
                    return;
                if (o.fertig) {
                    delete wurzel._offen[o.n];
                    if (a.ende)
                        a.ende(a.fehler);
                    return;
                }
                if (o.fehler !== undefined) {
                    a.fehler = Sprache.deutsch ? o.fehler : o.error;
                    return;
                }
                if (a.zeile)
                    a.zeile(o);
            }
        }
        stderr: SplitParser {
            onRead: z => console.warn("orchard-mail:", z)
        }
        onExited: code => {
            wurzel.bereit = false;
            // Offene Aufträge sind verloren: melden, dann neu starten.
            for (const n in wurzel._offen) {
                const a = wurzel._offen[n];
                if (a.ende)
                    a.ende(Sprache.t("Der Mail-Helfer wurde beendet.", "The mail helper stopped."));
            }
            wurzel._offen = {};
            neustart.start();
        }
    }
    Timer {
        id: neustart
        interval: 2000
        onTriggered: prozess.running = true
    }
}
