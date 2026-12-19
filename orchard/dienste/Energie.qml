pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Nachtlicht, Wachhalten, Sperren und Ausschalten.
Singleton {
    id: wurzel

    property bool wach: false
    property bool nacht: false
    property bool nachtDa: false
    signal sperreGewuenscht

    function sperren() {
        sperreGewuenscht();
    }
    function tue(was) {
        const befehle = {
            schlafen: ["systemctl", "suspend"],
            neustart: ["systemctl", "reboot"],
            ausschalten: ["systemctl", "poweroff"],
            abmelden: ["hyprctl", "dispatch", "hl.dsp.exit()"]
        };
        if (befehle[was])
            Quickshell.execDetached(befehle[was]);
    }

    Process {
        running: true
        command: ["sh", "-c", "command -v hyprsunset"]
        onExited: rc => wurzel.nachtDa = rc === 0
    }
    // Läuft das Nachtlicht schon, bekommt es die neue Farbe sofort.
    readonly property int waerme: Einstellungen.wert("energie.nachtWaerme", 4200)
    onWaermeChanged: if (nacht && nachtDa)
        Quickshell.execDetached(["hyprctl", "hyprsunset", "temperature", String(waerme)])
    Process {
        running: wurzel.nacht && wurzel.nachtDa
        command: ["hyprsunset", "-t", String(wurzel.waerme)]
    }
}
