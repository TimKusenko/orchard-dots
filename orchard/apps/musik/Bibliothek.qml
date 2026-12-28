pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste

// Verbindung zum Dienst orchard-musik: Befehle hin, Antworten und Ereignisse zurück.
// Der Dienst spielt weiter, wenn das Fenster zu ist.
Singleton {
    id: wurzel

    readonly property bool verbunden: sockel.connected
    property bool bereit: false
    property string basis: "" // Weitergabe auf 127.0.0.1 für Cover
    property var quellen: []
    property int version: 0
    property var stand: ({})
    property var laden: ({})
    // Spotify (orchard-spotify): verbunden, geraet (Ton freigeschaltet), motor, anmeldung, aktiv, konto …
    property var spotify: ({})
    readonly property bool spotifyDa: spotify.verbunden === true
    property string musikordner: ""
    property string meldung: ""
    property bool meldungGut: false
    property bool meldungSchritt: false // läuft gerade (Kreisel), z. B. „Spotify-Lautsprecher startet …“
    property string meldungAktion: "" // Knopf an der Meldung: nochmal | freischalten
    property real _empfangen: 0
    property real ort: 0
    property int gebraucht: 0 // Ansichten, die die laufende Stelle zeigen
    readonly property var titel: stand.titel ?? null
    readonly property bool laeuft: stand.laeuft ?? false
    readonly property real laenge: stand.laenge ?? 0
    readonly property bool hatServer: quellen.some(q => q.art === "server")
    readonly property bool ohneNetz: quellen.some(q => q.art === "server" && !q.online) || Einstellungen.wert("musik.nurOffline", false)
    // Titel aus dem Netz mit Herz oder heruntergeladen: dann ist die Mediathek auch ohne eigene Quellen nicht leer.
    property int netzTitel: 0
    readonly property bool leer: bereit && quellen.length === 0 && (stand.anzahl ?? 0) === 0 && netzTitel === 0
    property var _warte: ({})
    // Zähler als Objekt: Hochzählen aus einer Bindung heraus löst keine Schleife aus.
    readonly property var _zaehler: ({ n: 0 })
    property int _versuche: 0

    function rufe(b, args, dann) {
        if (!sockel.connected) {
            dann?.({ fehler: "Der Musikdienst läuft nicht.", error: "The music service is not running." });
            return;
        }
        const n = ++_zaehler.n;
        if (dann)
            _warte[n] = dann;
        sockel.write(JSON.stringify(Object.assign({ b: b, n: n }, args ?? {})) + "\n");
        sockel.flush();
    }
    // Ruft und zeigt Fehler als Meldung; dann(o) nur bei Erfolg.
    function tue(b, args, dann) {
        rufe(b, args, o => {
            if (o.fehler !== undefined)
                melde(Sprache.t(o.fehler, o.error), false);
            else
                dann?.(o);
        });
    }
    function melde(text, gut, schritt, aktion) {
        meldung = text;
        meldungGut = gut === true;
        meldungSchritt = schritt === true;
        meldungAktion = aktion ?? "";
    }
    // Knopf an einer Meldung: Spotify noch einmal versuchen oder den Ton hier neu freischalten.
    function meldungKnopf() {
        const a = meldungAktion;
        melde("", true);
        if (a === "nochmal")
            tue("sp_nochmal", {});
        else if (a === "freischalten") {
            melde(Sprache.t("Bestätige die Freigabe im Browser …", "Confirm in your browser …"), false, true);
            rufe("sp_geraet_anmelden", {}, o => {
                if (o.fehler !== undefined)
                    melde(Sprache.t(o.fehler, o.error), false);
                else
                    spotifyNeu();
            });
        }
    }
    function cover(id, g) {
        return id && basis !== "" ? basis + "/c/" + encodeURIComponent(id) + "?g=" + (g > 300 ? 600 : 300) : "";
    }
    function taste(was) {
        tue("taste", { was: was });
    }
    function spiele(args) {
        tue("spiele", args);
    }
    function zeit(s) {
        const n = Math.max(0, Math.floor(s || 0)), h = Math.floor(n / 3600), m = Math.floor(n / 60) % 60;
        return (h > 0 ? h + ":" + String(m).padStart(2, "0") : m) + ":" + String(n % 60).padStart(2, "0");
    }
    function dauer(s) {
        const m = Math.round((s || 0) / 60);
        return m >= 60 ? Math.floor(m / 60) + Sprache.t(" Std. ", " h ") + (m % 60) + " min" : m + " min";
    }
    function groesse(b) {
        const g = b / 1073741824;
        return g >= 1 ? g.toLocaleString(Sprache.gebiet, "f", 1) + " GB" : Math.round(b / 1048576) + " MB";
    }
    function _ortJetzt() {
        return (stand.ort ?? 0) + (laeuft && !(stand.puffert ?? false) ? (Date.now() - _empfangen) / 1000 : 0);
    }
    function _lies(z) {
        let o;
        try {
            o = JSON.parse(z);
        } catch (e) {
            return;
        }
        if (o.n !== undefined && o.e === undefined) {
            const f = _warte[o.n];
            delete _warte[o.n];
            f?.(o);
            return;
        }
        if (o.e === "stand") {
            stand = o;
            _empfangen = Date.now();
            ort = o.ort ?? 0;
        } else if (o.e === "bibliothek") {
            version = o.v;
            netzTitel = o.netz ?? netzTitel;
        }
        else if (o.e === "quellen")
            quellen = o.liste;
        else if (o.e === "laden")
            laden = o;
        else if (o.e === "spotify")
            spotify = Object.assign({}, spotify, o);
        else if (o.e === "meldung")
            melde(Sprache.t(o.de, o.en), o.gut, o.schritt, o.aktion);
    }
    function spotifyNeu() {
        rufe("sp_status", { konto: true }, o => {
            if (o.fehler === undefined)
                spotify = o;
        });
    }
    function verbinde() {
        starter.running = true;
    }

    Component.onCompleted: verbinde()

    Process {
        id: starter
        command: ["orchard-musik", "start"]
        onExited: code => {
            if (code === 0)
                sockel.connected = true;
            else
                wurzel.melde(Sprache.t("Der Musikdienst startet nicht. Fehlt mpv oder Python?", "The music service does not start. Is mpv or Python missing?"), false);
        }
    }
    Socket {
        id: sockel
        path: (Quickshell.env("XDG_RUNTIME_DIR") || Quickshell.env("HOME") + "/.local/state/orchard") + "/orchard-musik/dienst.sock"
        parser: SplitParser {
            onRead: z => wurzel._lies(z)
        }
        onConnectedChanged: {
            if (connected) {
                wurzel._versuche = 0;
                wurzel.rufe("hallo", {}, o => {
                    wurzel.basis = "http://127.0.0.1:" + o.port + "/" + o.schluessel;
                    wurzel.quellen = o.quellen ?? [];
                    wurzel.laden = o.laden ?? {};
                    wurzel.musikordner = o.musikordner ?? "";
                    wurzel.version = o.v ?? 0;
                    wurzel.netzTitel = o.netz ?? 0;
                    wurzel.bereit = true;
                    wurzel.spotifyNeu();
                });
            } else if (wurzel._versuche < 5) {
                // Dienst beendet (z. B. lange nichts gespielt): neu starten.
                wurzel._versuche++;
                neu.restart();
            }
        }
    }
    Timer {
        id: neu
        interval: 400
        onTriggered: wurzel.verbinde()
    }
    // Stelle im Lied: rechnet selbst weiter, nur solange jemand hinsieht.
    Timer {
        interval: 500
        repeat: true
        running: wurzel.gebraucht > 0 && wurzel.laeuft
        onTriggered: wurzel.ort = wurzel._ortJetzt()
    }
    // Einstellungen wirken sofort: der Dienst liest sie bei jedem Befehl neu.
    Connections {
        target: Einstellungen
        function onEigeneChanged() {
            nachlesen.restart();
        }
    }
    Timer {
        id: nachlesen
        interval: 700 // Einstellungen speichern nach 250 ms
        onTriggered: if (wurzel.verbunden)
            wurzel.rufe("stand", {})
    }
}
