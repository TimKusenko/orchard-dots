import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine

// Zuhören für den Assistenten. Zwei Wege, ein Ergebnis:
// – Mikrofon-Knopf: eigener Aufruf „orchard-weckwort hoere“, der Text kommt Zeile für Zeile.
// – Weckwort: Der Dienst hört nach dem Weckwort selbst weiter zu und schreibt mit (zuhoeren.json);
//   hier wird nur mitgelesen, solange er zuhört. Kein Dauer-Timer, kein Ton verlässt den Rechner.
Scope {
    id: wurzel

    property bool aktiv: false
    property string text: "" // was bisher verstanden wurde
    property string meldung: ""
    readonly property bool bereit: _bereit // Spracherkennung geladen (Einstellungen → Assistent)
    readonly property bool sofort: Einstellungen.wert("assistent.weckwortSenden", true)
    property bool _bereit: false
    property bool _dienst: false
    property real _nummer: -1
    property real _beginn: 0
    readonly property string _lauf: (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/orchard-weckwort"
    signal fertig(string text)

    function starte(vomDienst) {
        meldung = "";
        if (vomDienst) {
            if (aktiv && !_dienst)
                ruf.abbrechen();
            text = "";
            _dienst = true;
            _nummer = -1;
            _beginn = Date.now();
            aktiv = true;
            mitlesen.reload();
            return;
        }
        if (aktiv) {
            stopp();
            return;
        }
        merker.reload();
        text = "";
        aktiv = true;
        ruf.rufe(["orchard-weckwort", "hoere"]);
    }
    function stopp() {
        if (_dienst)
            stoppDatei.setText("1\n");
        else
            ruf.abbrechen();
        aktiv = false;
        _dienst = false;
    }
    // Erster Buchstabe groß: die Erkennung liefert alles klein.
    function _satz(t) {
        t = (t || "").trim();
        return t === "" ? "" : t.charAt(0).toUpperCase() + t.slice(1);
    }
    function _ende(o) {
        aktiv = false;
        _dienst = false;
        if (o.zustand === "fertig" && (o.text || "").trim() !== "") {
            text = _satz(o.text);
            fertig(text);
        } else {
            text = "";
            meldung = o.zustand === "fehler" ? o.text : Sprache.t("Nichts verstanden. Nochmal?", "Didn’t catch that. Again?");
            vergessen.restart();
        }
    }

    // Spracherkennung geladen? Nur beim Start und vor jedem Zuhören gelesen.
    FileView {
        id: merker
        path: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/orchard/weckwort/bereit.json"
        printErrors: false
        onLoaded: wurzel._bereit = text().indexOf("\"modelle\"") >= 0
        onLoadFailed: wurzel._bereit = false
    }

    Ruf {
        id: ruf
        onZeile: o => {
            if (o.zustand === "hoert")
                wurzel.text = wurzel._satz(o.text);
            else if (o.zustand)
                wurzel._ende(o);
        }
        onFertig: (code, meldung) => {
            if (code !== 0 && wurzel.aktiv && !wurzel._dienst) {
                wurzel.aktiv = false;
                wurzel.meldung = meldung || Sprache.t("Zuhören ging nicht. Ist ein Mikrofon da?", "Listening failed. Is there a microphone?");
                vergessen.restart();
            }
        }
    }

    // Mitlesen beim Dienst: nur solange er zuhört, höchstens 25 Sekunden.
    FileView {
        id: mitlesen
        path: wurzel._lauf + "/zuhoeren.json"
        printErrors: false
        onLoaded: {
            if (!wurzel._dienst)
                return;
            let o;
            try {
                o = JSON.parse(text());
            } catch (e) {
                return;
            }
            // Der Dienst schreibt „hört“, bevor er den Assistenten ruft. Ältere Einträge zählen nicht.
            if (wurzel._nummer < 0) {
                if (Date.now() / 1000 - (o.zeit ?? 0) > 30)
                    return;
                wurzel._nummer = o.n;
            }
            if (o.n !== wurzel._nummer)
                return;
            if (o.zustand === "hoert")
                wurzel.text = wurzel._satz(o.text);
            else
                wurzel._ende(o);
        }
    }
    Timer {
        interval: 200
        repeat: true
        running: wurzel._dienst
        onTriggered: {
            if (Date.now() - wurzel._beginn > 25000) {
                wurzel._ende({ zustand: "leer" });
                return;
            }
            mitlesen.reload();
        }
    }
    FileView {
        id: stoppDatei
        path: wurzel._lauf + "/stopp"
        printErrors: false
        atomicWrites: false
    }
    Timer {
        id: vergessen
        interval: 4000
        onTriggered: wurzel.meldung = ""
    }
}
