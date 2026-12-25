pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    id: wurzel

    readonly property var alle: Mpris.players.values
    // Von Hand gewählt, sonst der laufende, sonst der zuletzt gelaufene.
    readonly property var spieler: _gewaehlt ?? alle.find(s => s.isPlaying) ?? _letzter ?? alle[0] ?? null
    property var _gewaehlt: null
    property var _letzter: null
    readonly property bool da: spieler !== null && (spieler.trackTitle || "") !== ""
    readonly property bool laeuft: spieler?.isPlaying ?? false
    // Lokale Datei des Lieds (für .lrc daneben), sonst "".
    readonly property string datei: {
        const u = String(spieler?.metadata?.["xesam:url"] ?? "");
        return u.startsWith("file://") ? decodeURIComponent(u.slice(7)) : u.startsWith("/") ? u : "";
    }

    // Stelle im Lied: MPRIS meldet sie nicht von selbst; nachfragen nur, solange man sie sieht (gebraucht > 0).
    property int gebraucht: 0
    readonly property real laenge: spieler?.lengthSupported ? Math.max(0, spieler.length) : 0
    property real ort: 0
    readonly property real anteil: laenge > 0 ? Math.max(0, Math.min(1, ort / laenge)) : 0
    onSpielerChanged: frage()
    onLaengeChanged: frage()
    onGebrauchtChanged: frage()
    onLaeuftChanged: frage()

    // Anzeigename eines Players: mpv heißt bei Orchard „Musik".
    function name(s) {
        const n = s?.identity || s?.dbusName || "";
        return /^mpv$/i.test(n) ? Sprache.t("Musik", "Music") : /^spotifyd/i.test(n) ? "Spotify" : n.replace(/^org\.mpris\.MediaPlayer2\./, "");
    }
    // Nächster Player in der Liste (Pille „Player").
    function naechster() {
        if (alle.length > 1)
            _gewaehlt = alle[(alle.indexOf(spieler) + 1) % alle.length];
    }
    function waehle(s) {
        _gewaehlt = s;
    }
    function frage() {
        ort = spieler?.position ?? 0;
    }
    function springe(anteil) {
        if (!(spieler?.canSeek ?? false))
            return;
        ort = anteil * laenge;
        spieler.position = ort;
    }
    function zeit(t) {
        const n = Math.max(0, Math.floor(t)), h = Math.floor(n / 3600), m = Math.floor(n / 60) % 60;
        return (h > 0 ? h + ":" + String(m).padStart(2, "0") : m) + ":" + String(n % 60).padStart(2, "0");
    }

    Timer {
        interval: 1000
        running: wurzel.gebraucht > 0 && wurzel.laeuft && wurzel.laenge > 0 && !Flaechen.gesperrt
        repeat: true
        onTriggered: wurzel.frage()
    }
    Instantiator {
        model: Mpris.players
        delegate: Connections {
            required property var modelData
            target: modelData
            function onPlaybackStateChanged() {
                if (modelData.isPlaying)
                    wurzel._letzter = modelData;
            }
            Component.onDestruction: {
                if (wurzel._letzter === modelData)
                    wurzel._letzter = null;
                if (wurzel._gewaehlt === modelData)
                    wurzel._gewaehlt = null;
            }
        }
    }
}
