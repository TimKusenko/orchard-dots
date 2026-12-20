pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.UPower

// Nachtlicht, Energieprofil, Wachhalten, Sperren und Ausschalten.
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

    // Energieprofil: braucht power-profiles-daemon (oder einen Ersatz mit demselben Busnamen).
    property bool profilDa: false
    readonly property var profile: [
        { id: PowerProfile.PowerSaver, symbol: "eco", de: "Sparsam", en: "Saver" },
        { id: PowerProfile.Balanced, symbol: "balance", de: "Ausgewogen", en: "Balanced" },
        { id: PowerProfile.Performance, symbol: "bolt", de: "Leistung", en: "Performance" }
    ].filter(p => p.id !== PowerProfile.Performance || PowerProfiles.hasPerformanceProfile)
    readonly property var profil: profilDa ? profile.find(p => p.id === PowerProfiles.profile) ?? profile[1] : profile[1]
    function setzeProfil(id) {
        if (profilDa)
            PowerProfiles.profile = id;
    }
    function naechstesProfil() {
        setzeProfil(profile[(profile.indexOf(profil) + 1) % profile.length].id);
    }
    Process {
        running: true
        command: ["sh", "-c", "cd /usr/share/dbus-1/system-services && ls net.hadess.PowerProfiles.service org.freedesktop.UPower.PowerProfiles.service 2>/dev/null | grep -q ."]
        onExited: rc => wurzel.profilDa = rc === 0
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
