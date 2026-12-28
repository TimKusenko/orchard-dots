import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine

// Verbindung zum Kern (orchard-kern → orchard-ki hier, im lokalen Dienst, über SSH oder auf einem Server):
// Anbieter, Gespräche und der laufende Chat. Wo der Kern läuft, ist nur eine Einstellung (assistent.kernOrt).
// Der Chat hat einen eigenen Prozess, weil er während der Antwort Rückfragen stellt (stdin bleibt offen).
Scope {
    id: wurzel

    property var anbieter: []
    property var freigaben: []
    property string heim: ""
    property bool geladen: false
    property var gespraeche: []
    property string suchtext: ""

    property string aktuell: "" // Kennung des gezeigten Gesprächs, leer = neues
    property bool agent: false
    property bool vertraulich: false
    readonly property ListModel zeilen: ListModel {
        dynamicRoles: false
    }

    property string lauf: "" // Gespräch, zu dem die laufende Antwort gehört
    property bool denkt: false
    property string tut: ""
    property var frage: null // offene Rückfrage des Helfers
    property string fehler: ""
    property var modelle: ({})
    property string modellFehler: ""
    readonly property bool modelleLaden: modellRuf.laeuft

    readonly property bool laeuft: prozess.running
    readonly property bool sicht: laeuft && lauf === aktuell
    readonly property var wahl: anbieter.find(a => a.id === Einstellungen.wert("assistent.anbieter", "")) ?? anbieter.find(a => a.art === "ollama") ?? anbieter[0] ?? null
    readonly property string modell: wahl ? (Einstellungen.wert("assistent.modelle." + wahl.id, wahl.modell ?? "")) : ""
    readonly property bool programm: wahl !== null && (wahl.art === "claude" || wahl.art === "codex")
    readonly property bool lokal: wahl !== null && istLokal(wahl, modell)
    readonly property bool gewaehlt: wahl !== null && wahl.id === Einstellungen.wert("assistent.anbieter", "")
    // Eine Vorauswahl allein reicht nicht: Gesendet wird nur an einen Anbieter, den jemand gewählt hat.
    readonly property bool bereit: gewaehlt && (programm ? wahl.vorhanden && wahl.schirm && (wahl.ordner ?? "") !== "" : modell !== "" && (wahl.art !== "openai" || wahl.schluessel))

    // Der Helfer sendet nur, wenn „an" ausdrücklich in der Datei steht. Einen Anbieter zu wählen, ist dieses Ja.
    readonly property bool _jaFehlt: Einstellungen.wert("assistent.an", true) && Einstellungen.wert("assistent.anbieter", "") !== "" && Einstellungen._hole(Einstellungen.eigene, ["assistent", "an"]) !== true
    on_JaFehltChanged: if (_jaFehlt)
        Qt.callLater(() => Einstellungen.setze("assistent.an", true))

    property string _strom: ""
    property string _puffer: ""
    property string _gesendet: "" // bis der Helfer die Frage gespeichert hat
    signal nichtGesendet(string text)
    signal begonnen(string id) // ein neues Gespräch liegt jetzt auf der Platte

    // Gleiche Regel wie im Helfer, hier nur für die Plakette. Entschieden wird dort.
    function istLokal(a, m) {
        return a.lokal === true && !/[:-]cloud$/.test(m);
    }

    function ladeAnbieter() {
        anbieterRuf.rufe(["orchard-kern", "anbieter"]);
    }
    function ladeGespraeche() {
        listeRuf.rufe(["orchard-kern", "gespraeche"], suchtext || "\n");
    }
    function ladeModelle(id) {
        modellFehler = "";
        modellRuf.rufe(["orchard-kern", "modelle", id]);
    }
    function waehle(id, m) {
        Einstellungen.setze("assistent.anbieter", id);
        const a = anbieter.find(x => x.id === id);
        if (m !== "" || a?.art === "claude" || a?.art === "codex")
            Einstellungen.setze("assistent.modelle." + id, m);
    }

    function neu() {
        aktuell = "";
        agent = false;
        vertraulich = false;
        fehler = "";
        zeilen.clear();
    }
    function oeffne(id) {
        if (id === aktuell)
            return;
        fehler = "";
        gespraechRuf.rufe(["orchard-kern", "gespraech", id]);
    }
    function aendere(id, o) {
        setzRuf.rufe(["orchard-kern", "gespraech-setze", id], JSON.stringify(o));
    }
    // Eine Aktion aus dem Chat zurücknehmen; der Kern macht das genau einmal und meldet das Gespräch neu.
    function zuruecknehmen(wid) {
        if (aktuell !== "" && wid !== "" && !laeuft)
            rueckRuf.rufe(["orchard-kern", "rueckgaengig", aktuell, wid]);
    }
    function loesche(id) {
        if (lauf === id)
            stopp();
        if (aktuell === id)
            neu();
        setzRuf.rufe(["orchard-kern", "gespraech-loesche", id]);
    }

    // bilder: absolute Pfade (höchstens vier); orchard-ki prüft, ob das Modell sie sehen kann, sonst geht nichts hinaus.
    function sende(text, bilder) {
        const b = bilder ?? [];
        if (laeuft || (text.trim() === "" && b.length === 0) || !bereit)
            return false;
        _zeige([{ rolle: "nutzer", text: text, bilder: b.map(p => ({ pfad: p, name: p.split("/").pop() })) }], true);
        _gesendet = text;
        _starte(b.length > 0 ? { frage: text, bilder: b } : { frage: text });
        return true;
    }
    function wiederhole() {
        if (laeuft || aktuell === "" || !bereit)
            return;
        _bisFrage();
        _starte({ frage: "", wiederholen: true });
    }
    // Die letzte Frage ändern und neu beantworten lassen.
    function bearbeite(text) {
        if (laeuft || aktuell === "" || !bereit || text.trim() === "")
            return false;
        const i = _bisFrage();
        if (i < 0)
            return false;
        zeilen.setProperty(i, "text", text);
        _starte({ frage: text, wiederholen: true });
        return true;
    }
    function _bisFrage() {
        let i = zeilen.count - 1;
        while (i >= 0 && zeilen.get(i).rolle !== "nutzer")
            i--;
        while (i >= 0 && zeilen.count > i + 1)
            zeilen.remove(zeilen.count - 1);
        return i;
    }
    function _starte(o) {
        fehler = "";
        denkt = false;
        tut = "";
        _strom = "";
        _puffer = "";
        lauf = aktuell;
        prozess.auftrag = JSON.stringify(Object.assign({ gespraech: aktuell, anbieter: wahl.id, modell: modell, agent: agent && !programm, vertraulich: vertraulich }, o));
        prozess.stdinEnabled = true;
        prozess.running = true;
    }
    function stopp() {
        frage = null;
        if (!prozess.running)
            return;
        prozess.write(JSON.stringify({ stopp: true }) + "\n");
        notaus.restart();
    }
    // Nur das ausdrückliche Ja zu genau dieser Frage zählt, der Helfer prüft die Kennung noch einmal.
    function antworte(id, ja) {
        if (frage === null || frage.id !== id)
            return;
        frage = null;
        prozess.write(JSON.stringify({ antwort: { id: id, ja: ja === true } }) + "\n");
    }

    // Nur Geändertes anfassen, damit die Liste beim Mitlesen nicht springt.
    function _zeige(nachrichten, dazu) {
        const neu = [];
        for (const m of nachrichten)
            if (m.rolle !== "assistent" || (m.text ?? "") !== "")
                neu.push({ rolle: m.rolle, text: m.text ?? "", bilder: (m.bilder ?? []).length > 0 ? JSON.stringify(m.bilder) : "", name: m.name ?? "", was: m.was ?? "", stand: m.stand ?? "", anbieter: m.anbieter ?? "", modell: m.modell ?? "", lokal: m.lokal === true, abgebrochen: m.abgebrochen === true, ohneWerkzeug: m.ohneWerkzeug === true, live: false, wid: m.rolle === "werkzeug" ? m.id ?? "" : "", rueck: m.rueck !== undefined && m.rueck !== null, rueckgaengig: m.rueckgaengig === true, optionen: (m.optionen ?? []).length > 0 ? JSON.stringify(m.optionen) : "" });
        if (dazu) {
            for (const n of neu)
                zeilen.append(n);
            return;
        }
        while (zeilen.count > neu.length)
            zeilen.remove(zeilen.count - 1);
        for (let i = 0; i < neu.length; i++)
            if (i < zeilen.count)
                zeilen.set(i, neu[i]);
            else
                zeilen.append(neu[i]);
    }
    function _giesse() {
        if (_puffer === "")
            return;
        _strom += _puffer;
        _puffer = "";
        if (lauf !== aktuell)
            return;
        const i = zeilen.count - 1;
        if (i >= 0 && zeilen.get(i).live)
            zeilen.setProperty(i, "text", _strom);
        else
            _live();
    }
    function _live() {
        zeilen.append({ rolle: "assistent", text: _strom, bilder: "", name: "", was: "", stand: "", anbieter: wahl?.name ?? "", modell: modell, lokal: lokal, abgebrochen: false, ohneWerkzeug: false, live: true, wid: "", rueck: false, rueckgaengig: false, optionen: "" });
    }

    function _nimm(o) {
        if (o.text !== undefined) {
            _puffer += o.text;
            denkt = false;
            tut = "";
            if (!giesser.running)
                giesser.start();
        } else if (o.nachrichten !== undefined) {
            giesser.stop();
            _puffer = "";
            _strom = "";
            tut = "";
            if (lauf === aktuell)
                _zeige(o.nachrichten, false);
        } else if (o.gespraech !== undefined) {
            if (aktuell === "" && lauf === "")
                aktuell = o.gespraech.id;
            if (lauf === "")
                begonnen(o.gespraech.id);
            lauf = o.gespraech.id;
            _gesendet = "";
            ladeGespraeche();
        } else if (o.rueckfrage !== undefined) {
            frage = o.rueckfrage;
            Klang.spiele("mitteilung");
        } else if (o.rueckfrageEnde !== undefined) {
            if (frage !== null && frage.id === o.rueckfrageEnde)
                frage = null;
        } else if (o.werkzeug !== undefined) {
            tut = Werkzeuge.name(o.werkzeug.name) + (o.werkzeug.was ? "  " + o.werkzeug.was : "");
        } else if (o.denkt) {
            denkt = true;
        } else if (o.fehler !== undefined) {
            fehler = Sprache.deutsch ? o.fehler : o.error;
        }
    }

    Component.onCompleted: {
        ladeAnbieter();
        ladeGespraeche();
    }

    Timer {
        id: giesser
        interval: 90 // sammelt Wörter, damit nicht jedes einzelne neu gesetzt wird
        onTriggered: wurzel._giesse()
    }
    Timer {
        id: notaus
        interval: 3000
        onTriggered: if (prozess.running)
            prozess.signal(9)
    }

    Process {
        id: prozess
        property string auftrag: ""
        command: ["orchard-kern", "chat"]
        environment: ({
                ORCHARD_LANG: Sprache.deutsch ? "de" : "en"
            })
        onStarted: {
            write(auftrag + "\n");
            auftrag = "";
        }
        stdout: SplitParser {
            onRead: z => {
                let o;
                try {
                    o = JSON.parse(z);
                } catch (e) {
                    return;
                }
                wurzel._nimm(o);
            }
        }
        stderr: SplitParser {
            onRead: z => console.warn("orchard-kern:", z)
        }
        onExited: code => {
            notaus.stop();
            giesser.stop();
            wurzel._giesse();
            wurzel.frage = null;
            // Abgelehnt, bevor etwas hinausging: Text zurück ins Eingabefeld.
            if (wurzel._gesendet !== "") {
                if (wurzel.lauf === wurzel.aktuell) {
                    if (wurzel.zeilen.count > 0)
                        wurzel.zeilen.remove(wurzel.zeilen.count - 1);
                    wurzel.nichtGesendet(wurzel._gesendet);
                }
                wurzel._gesendet = "";
            }
            wurzel.denkt = false;
            wurzel.tut = "";
            wurzel.lauf = "";
            if (code !== 0 && wurzel.fehler === "")
                wurzel.fehler = Sprache.t("Der Helfer wurde beendet.", "The helper was stopped.");
            wurzel.ladeGespraeche();
        }
    }

    Ruf {
        id: anbieterRuf
        onZeile: o => {
            wurzel.anbieter = o.anbieter;
            wurzel.freigaben = o.freigaben;
            wurzel.heim = o.heim;
            wurzel.geladen = true;
        }
        onFertig: (code, meldung) => {
            if (code !== 0)
                wurzel.fehler = meldung || Sprache.t("Der Helfer orchard-ki fehlt.", "The helper orchard-ki is missing.");
        }
    }
    Ruf {
        id: listeRuf
        onZeile: o => wurzel.gespraeche = o.gespraeche
    }
    Ruf {
        id: modellRuf
        onZeile: o => wurzel.modelle = Object.assign({}, wurzel.modelle, { [o.anbieter]: o.modelle })
        onFertig: (code, meldung) => wurzel.modellFehler = meldung
    }
    Ruf {
        id: gespraechRuf
        onZeile: o => {
            const g = o.gespraech;
            wurzel.aktuell = g.id;
            wurzel.agent = g.agent === true;
            wurzel.vertraulich = g.vertraulich === true;
            wurzel.zeilen.clear();
            wurzel._zeige(g.nachrichten, false);
            if (wurzel.sicht && wurzel._strom !== "")
                wurzel._live();
        }
        onFertig: (code, meldung) => {
            if (code !== 0)
                wurzel.fehler = meldung;
        }
    }
    Ruf {
        id: rueckRuf
        onZeile: o => {
            if (o.nachrichten !== undefined)
                wurzel._zeige(o.nachrichten, false);
        }
        onFertig: (code, meldung) => {
            if (code !== 0)
                wurzel.fehler = meldung;
        }
    }
    Ruf {
        id: setzRuf
        reihe: true
        onFertig: (code, meldung) => {
            if (code !== 0)
                wurzel.fehler = meldung;
            wurzel.ladeGespraeche();
        }
    }
}
