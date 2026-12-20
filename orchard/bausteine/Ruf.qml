import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste

// Ruft einen Helfer auf und liest seine JSON-Zeilen. Geheimes nur über eingabe (stdin), nie als Argument.
// Kommt ein neuer Ruf, während der alte läuft, wird der alte beendet und der neue danach gestartet.
// Mit reihe: true laufen alle nacheinander zu Ende – für Rufe, die etwas speichern oder löschen.
Scope {
    id: wurzel

    property bool reihe: false
    readonly property bool laeuft: prozess.running || _naechster !== null || _warten.length > 0
    property var _warten: []
    property var _naechster: null
    property string _meldung: ""
    property string _eingabe: ""
    signal zeile(var o)
    signal fertig(int code, string meldung)

    function rufe(befehl, eingabe) {
        const n = { befehl: befehl, eingabe: eingabe ?? "" };
        if (reihe && laeuft)
            _warten = _warten.concat([n]);
        else if (prozess.running) {
            _naechster = n;
            prozess.signal(15);
        } else
            _starte(n);
    }
    function abbrechen() {
        _warten = [];
        _naechster = null;
        if (prozess.running)
            prozess.signal(15);
    }
    function _weiter() {
        if (prozess.running || _naechster !== null || _warten.length === 0)
            return;
        const n = _warten[0];
        _starte(n);
        _warten = _warten.slice(1);
    }
    function _starte(n) {
        _naechster = null;
        _meldung = "";
        _eingabe = n.eingabe;
        prozess.command = n.befehl;
        prozess.stdinEnabled = true;
        prozess.running = true;
    }

    Process {
        id: prozess
        environment: ({
                ORCHARD_LANG: Sprache.deutsch ? "de" : "en"
            })
        onStarted: {
            if (wurzel._eingabe !== "")
                write(wurzel._eingabe);
            wurzel._eingabe = "";
            stdinEnabled = false;
        }
        stdout: SplitParser {
            onRead: z => {
                if (wurzel._naechster !== null || z.trim() === "")
                    return;
                let o;
                try {
                    o = JSON.parse(z);
                } catch (e) {
                    console.warn("Keine JSON-Zeile von", prozess.command[0]);
                    return;
                }
                if (o && o.fehler !== undefined && o.error !== undefined)
                    wurzel._meldung = Sprache.deutsch ? o.fehler : o.error;
                else
                    wurzel.zeile(o);
            }
        }
        stderr: SplitParser {
            onRead: z => console.warn(prozess.command[0] + ":", z)
        }
        onExited: code => {
            if (wurzel._naechster !== null)
                Qt.callLater(() => wurzel._naechster !== null && wurzel._starte(wurzel._naechster));
            else {
                wurzel.fertig(code, wurzel._meldung);
                Qt.callLater(wurzel._weiter);
            }
        }
    }
}
