import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.dienste

// Kürzel der Tastatursprache. Hyprland meldet jeden Wechsel, darum fragt hier nichts regelmäßig nach.
Baustein {
    id: wurzel

    property string kurz: ""
    symbol: "keyboard"
    text: kurz
    da: kurz !== ""
    onGedrueckt: Quickshell.execDetached(["hyprctl", "switchxkblayout", "all", "next"])

    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (e.name === "activelayout")
                frage.running = true;
        }
    }
    Process {
        id: frage
        running: true
        command: ["hyprctl", "-j", "devices"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const l = JSON.parse(text).keyboards;
                    const t = l.find(k => k.main) ?? l[0];
                    wurzel.kurz = (t.layout.split(",")[t.active_layout_index ?? 0] ?? t.layout.split(",")[0]).trim().slice(0, 3).toUpperCase();
                } catch (e) {}
            }
        }
    }
}
