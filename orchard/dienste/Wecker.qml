pragma Singleton

import QtQuick
import Quickshell

// Ein Timer, der weiterläuft, auch wenn die Karte zu ist.
Singleton {
    id: wurzel

    property real ende: 0 // Zeitpunkt in ms, 0 = aus
    property real rest: 0 // Sekunden
    readonly property bool laeuft: ende > 0

    function starte(minuten) {
        ende = Date.now() + minuten * 60000;
        rest = minuten * 60;
    }
    function dazu(minuten) {
        if (laeuft)
            ende += minuten * 60000;
        _rechne();
    }
    function stoppe() {
        ende = 0;
        rest = 0;
    }
    function _rechne() {
        rest = Math.max(0, Math.ceil((ende - Date.now()) / 1000));
        if (rest > 0 || !laeuft)
            return;
        stoppe();
        Klang.spiele("mitteilung");
        Quickshell.execDetached(["notify-send", "-u", "critical", "-i", "alarm-symbolic", "-a", "Orchard", Sprache.t("Timer abgelaufen", "Timer finished")]);
    }
    Timer {
        interval: 1000
        repeat: true
        running: wurzel.laeuft
        onTriggered: wurzel._rechne()
    }
}
