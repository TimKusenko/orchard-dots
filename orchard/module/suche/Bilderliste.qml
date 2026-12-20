import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste

// Die Hintergrundbilder, gelesen erst, wenn sie jemand sehen will.
Scope {
    id: wurzel

    property bool an: false
    property bool geladen: false
    property var alle: []
    onAnChanged: if (an && !lesen.running)
        lesen.running = true

    Process {
        id: lesen
        command: ["find", "-L", Bild.pfad(Einstellungen.wert("bild.ordner", "~/Pictures/Wallpapers")), "-maxdepth", "4", "-type", "f", "(", "-iname", "*.jpg", "-o", "-iname", "*.jpeg", "-o", "-iname", "*.png", "-o", "-iname", "*.webp", ")", "-not", "-path", "*/.*"]
        stdout: StdioCollector {
            onStreamFinished: {
                wurzel.alle = text.split("\n").filter(p => p !== "").sort();
                wurzel.geladen = true;
            }
        }
    }
}
