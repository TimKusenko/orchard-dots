pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Sucht Updates über orchard-aktualisieren: von selbst höchstens alle N Stunden, nie im Akkubetrieb unter 30 %,
// nie bei Sperre oder getakteter Verbindung. Installiert wird nur sichtbar im Terminal.
Singleton {
    id: wurzel

    readonly property int stunden: Math.max(0, Einstellungen.wert("aktualisierung.stunden", 12))
    property var stand: null // letztes Ergebnis der Suche, siehe orchard-aktualisieren
    property var gemeldet: [] // schon mitgeteilte wichtige Updates
    property bool sucht: false
    property bool laeuft: false // ein Lauf im Terminal
    property string lauf: "" // Ergebnis des letzten Laufs: fertig, abgebrochen, fehler
    property real laufZeit: 0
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
    function installiere(was) {
        laeuft = true;
        Quickshell.execDetached(["kitty", "--class", "orchard-aktualisieren", "--title", Sprache.t("Updates", "Updates"), "env", "ORCHARD_LANG=" + (Sprache.deutsch ? "de" : "en"), "orchard-aktualisieren", was || "alles"]);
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
        laeuft = e.laeuft === true;
        // Wichtig: Sicherheitsupdates und ein neues Orchard, jedes nur einmal.
        const wichtig = arch.filter(p => p.wichtig).map(p => p.name + " " + p.neu).concat(orchardNeu ? ["orchard " + e.orchard.neu] : []);
        const neu = wichtig.filter(w => gemeldet.indexOf(w) < 0);
        if (neu.length > 0 && Einstellungen.wert("aktualisierung.melden", true))
            Quickshell.execDetached(["notify-send", "-a", "Orchard", "-i", "system-software-update", "--", Sprache.t(anzahl === 1 ? "1 Update" : anzahl + " Updates", anzahl === 1 ? "1 update" : anzahl + " updates"), neu.some(w => w.startsWith("orchard ")) ? Sprache.t("Eine neue Version von Orchard ist da.", "A new version of Orchard is available.") : Sprache.t("Darunter wichtige Sicherheitsupdates.", "Including important security updates.")]);
        gemeldet = wichtig;
        datei.setText(JSON.stringify({ stand: stand, gemeldet: gemeldet }));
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
                const l = JSON.parse(text());
                const war = wurzel.laeuft;
                wurzel.laeuft = l.ergebnis === "laeuft";
                wurzel.lauf = l.ergebnis;
                wurzel.laufZeit = l.zeit;
                if (war && !wurzel.laeuft) {
                    nachher.interval = 1500;
                    nachher.restart();
                }
            } catch (e) {}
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
