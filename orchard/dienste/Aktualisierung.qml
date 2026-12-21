pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Sucht Updates über orchard-aktualisieren: von selbst höchstens alle N Stunden, nie im Akkubetrieb unter 30 %,
// nie bei Sperre oder getakteter Verbindung. Installiert wird mit einem Knopf im Hintergrund („los“):
// eine Passwortfrage über Orchards eigenen Dialog, Fortschritt in aktualisierung-lauf.json.
Singleton {
    id: wurzel

    readonly property int stunden: Math.max(0, Einstellungen.wert("aktualisierung.stunden", 12))
    property var stand: null // letztes Ergebnis der Suche, siehe orchard-aktualisieren
    property var gemeldet: [] // schon mitgeteilte wichtige Updates
    property bool sucht: false
    property var laufStand: ({}) // Inhalt von aktualisierung-lauf.json
    readonly property string lauf: laufStand.ergebnis ?? "" // laeuft, fertig, fehler, abgebrochen, gestoppt
    readonly property real laufZeit: laufStand.zeit ?? 0
    // Läuft, solange die Datei es sagt und sich regt (Lebenszeichen alle 10 s); ein abgestürzter Lauf hängt nicht ewig.
    property real _jetzt: Date.now()
    readonly property bool laeuft: lauf === "laeuft" && _jetzt - laufZeit * 1000 < 60000 || _gestartet
    property bool _gestartet: false // zwischen Klick und erster Rückmeldung
    property real _klick: 0
    readonly property var schritte: laufStand.schritte ?? []
    readonly property string schritt: laufStand.schritt ?? ""
    readonly property int prozent: laufStand.prozent ?? 0
    readonly property var meldung: lauf !== "laeuft" ? (laufStand.meldung ?? null) : null
    property bool protokollAn: false // die Seite zeigt das Protokoll
    property string protokoll: ""
    property var altlasten: null // {pakete, dateien, anzahl} von orchard-altlasten, sonst null
    property bool _vonSelbst: false
    readonly property real _start: Date.now()

    readonly property var arch: stand?.arch?.pakete ?? []
    readonly property var aur: stand?.aur?.pakete ?? []
    readonly property var flatpak: stand?.flatpak?.pakete ?? []
    readonly property bool orchardNeu: (stand?.orchard?.neu ?? "") !== ""
    readonly property int anzahl: arch.length + aur.length + flatpak.length + (orchardNeu ? 1 : 0)
    readonly property real laden: stand?.arch?.laden ?? 0
    // Fehler der Suche, als [de, en]; leer = alles gefunden.
    readonly property var fehler: ["arch", "aur", "flatpak", "orchard"].map(n => stand?.[n]?.fehler).filter(f => f)
    readonly property string neustart: stand?.neustart ?? ""
    readonly property int pacnew: stand?.pacnew?.length ?? 0
    readonly property var nachrichten: stand?.nachrichten ?? []

    function suche() {
        if (sucht)
            return;
        _vonSelbst = false;
        sucher.running = true;
    }
    // Ein Knopf: alles im Hintergrund. trotzdem = Warnung zu Akku oder Platz gelesen.
    function starte(trotzdem) {
        if (laeuft)
            return;
        _klick = Date.now();
        _gestartet = true;
        gestartet.restart();
        Quickshell.execDetached(["env", "ORCHARD_LANG=" + (Sprache.deutsch ? "de" : "en"), "orchard-aktualisieren", "los"].concat(trotzdem ? ["--trotzdem"] : []));
    }
    // Arch-Nachricht mit Handgriff: gelesen und erledigt, dann weiter.
    function erledigt(adresse) {
        Quickshell.execDetached(["sh", "-c", "orchard-aktualisieren gelesen \"$1\" && exec orchard-aktualisieren los", "sh", adresse]);
        _klick = Date.now();
        _gestartet = true;
        gestartet.restart();
    }
    // Was Handarbeit braucht (AUR, Konflikte), sichtbar im Terminal.
    function installiere(was) {
        Quickshell.execDetached(["kitty", "--class", "orchard-aktualisieren", "--title", Sprache.t("Updates", "Updates"), "env", "ORCHARD_LANG=" + (Sprache.deutsch ? "de" : "en"), "orchard-aktualisieren", was || "alles"]);
    }
    // Beim Öffnen der Seite: Ist der Stand älter als eine Stunde, neu suchen. Dazu die Reste der alten Oberfläche.
    function auffrischen() {
        if (!laeuft && (stand?.zeit ?? 0) * 1000 < Date.now() - 3600000)
            suche();
        altlastenSucher.running = true;
    }
    function altlastenEntfernen() {
        Quickshell.execDetached(["kitty", "--class", "orchard-aktualisieren", "--title", Sprache.t("Alte Oberfläche entfernen", "Remove the old interface"), "env", "ORCHARD_LANG=" + (Sprache.deutsch ? "de" : "en"), "orchard-altlasten", "entferne"]);
    }
    // Zeitpunkt in Sekunden → „vor 5 Min.", „heute 14:02", „3. Dez."
    function wann(s) {
        if (!s)
            return Sprache.t("unbekannt", "unknown");
        const d = new Date(s * 1000), min = Math.round((Date.now() - d) / 60000);
        if (min < 1)
            return Sprache.t("gerade eben", "just now");
        if (min < 60)
            return Sprache.t("vor " + min + " Min.", min + " min ago");
        const heute = new Date().toDateString() === d.toDateString();
        if (heute)
            return Sprache.t("heute ", "today ") + d.toLocaleTimeString(Sprache.gebiet, "HH:mm");
        const tage = Math.round((Date.now() - d) / 86400000);
        if (tage < 7)
            return Sprache.t("vor " + Math.max(1, tage) + (tage <= 1 ? " Tag" : " Tagen"), Math.max(1, tage) + (tage <= 1 ? " day ago" : " days ago"));
        return d.toLocaleDateString(Sprache.gebiet, Sprache.deutsch ? "d. MMM yyyy" : "d MMM yyyy");
    }

    // Von selbst: fällig, Netz frei, genug Strom.
    function _vielleicht() {
        if (stunden === 0 || sucht || laeuft || Flaechen.gesperrt || Akku.da && !Akku.amNetz && Akku.prozent < 30)
            return;
        if (Date.now() - _start < 4 * 60000 || (stand?.zeit ?? 0) * 1000 > Date.now() - stunden * 3600000)
            return;
        _vonSelbst = true;
        sucher.running = true;
    }
    function _nimm(e) {
        // Ohne Verbindung bleibt das Alte stehen, statt plötzlich „alles aktuell" zu zeigen.
        if (_vonSelbst && e.arch?.fehler && stand)
            return;
        stand = e;
        // Wichtig: Sicherheitsupdates und ein neues Orchard, jedes nur einmal.
        const wichtig = arch.filter(p => p.wichtig).map(p => p.name + " " + p.neu).concat(orchardNeu ? ["orchard " + e.orchard.neu] : []);
        const neu = wichtig.filter(w => gemeldet.indexOf(w) < 0);
        if (neu.length > 0 && Einstellungen.wert("aktualisierung.melden", true))
            Quickshell.execDetached(["notify-send", "-a", "Orchard", "-i", "system-software-update", "--", Sprache.t(anzahl === 1 ? "1 Update" : anzahl + " Updates", anzahl === 1 ? "1 update" : anzahl + " updates"), neu.some(w => w.startsWith("orchard ")) ? Sprache.t("Eine neue Version von Orchard ist da.", "A new version of Orchard is available.") : Sprache.t("Darunter wichtige Sicherheitsupdates.", "Including important security updates.")]);
        gemeldet = wichtig;
        datei.setText(JSON.stringify({ stand: stand, gemeldet: gemeldet }));
    }

    Timer {
        id: gestartet
        interval: 20000 // kommt bis dahin nichts, ist der Start gescheitert
        onTriggered: wurzel._gestartet = false
    }
    Timer {
        interval: 15000
        running: wurzel.lauf === "laeuft"
        repeat: true
        onTriggered: wurzel._jetzt = Date.now()
    }
    Timer {
        interval: 30 * 60000
        running: wurzel.stunden > 0
        repeat: true
        onTriggered: wurzel._vielleicht()
    }
    Timer {
        interval: 4 * 60000 + 5000
        running: wurzel.stunden > 0
        onTriggered: wurzel._vielleicht()
    }
    // Nach einem Lauf, auch einem eigenen „pacman -Syu" im Terminal, neu nachsehen.
    Timer {
        id: nachher
        interval: 20000
        onTriggered: wurzel.suche()
    }
    Process {
        id: sucher
        command: ["orchard-aktualisieren", "suche"].concat(wurzel._vonSelbst ? ["--von-selbst"] : [])
        onRunningChanged: wurzel.sucht = running
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const e = JSON.parse(text);
                    if (!e.ausgelassen)
                        wurzel._nimm(e);
                } catch (x) {
                    console.warn("orchard-aktualisieren: keine Antwort");
                }
            }
        }
    }
    FileView {
        id: datei
        path: Einstellungen.zustandOrdner + "/aktualisierung.json"
        blockLoading: true
        printErrors: false
        Component.onCompleted: {
            try {
                const alt = JSON.parse(text());
                wurzel.stand = alt.stand ?? null;
                wurzel.gemeldet = alt.gemeldet ?? [];
            } catch (e) {}
        }
    }
    FileView {
        path: Einstellungen.zustandOrdner + "/aktualisierung-lauf.json"
        blockLoading: true
        printErrors: false
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const war = wurzel.laeuft;
                const l = JSON.parse(text());
                wurzel._jetzt = Date.now();
                wurzel.laufStand = l;
                if ((l.zeit ?? 0) * 1000 >= wurzel._klick - 1000)
                    wurzel._gestartet = false;
                if (war && !wurzel.laeuft) {
                    nachher.interval = 1500;
                    nachher.restart();
                }
            } catch (e) {}
        }
    }
    // Das Protokoll nur, solange es jemand ansieht.
    FileView {
        id: protokollDatei
        path: wurzel.protokollAn ? Einstellungen.zustandOrdner + "/aktualisierung-protokoll.txt" : ""
        printErrors: false
        watchChanges: wurzel.protokollAn && wurzel.laeuft
        onFileChanged: reload()
        onLoaded: {
            const zeilen = text().split("\n");
            wurzel.protokoll = zeilen.slice(-200).join("\n");
        }
    }
    Process {
        id: altlastenSucher
        command: ["sh", "-c", "command -v orchard-altlasten >/dev/null && exec orchard-altlasten zeige --json"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const a = JSON.parse(text);
                    wurzel.altlasten = (a.anzahl ?? 0) > 0 ? a : null;
                } catch (x) {
                    wurzel.altlasten = null;
                }
            }
        }
    }
    FileView {
        path: "/var/log/pacman.log"
        preload: false
        printErrors: false
        watchChanges: wurzel.stunden > 0 && wurzel.anzahl > 0
        onFileChanged: {
            if (wurzel.laeuft)
                return;
            nachher.interval = 20000;
            nachher.restart();
        }
    }
}
