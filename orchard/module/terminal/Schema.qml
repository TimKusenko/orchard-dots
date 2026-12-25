pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste

// Das gewählte Farbschema, fertig gerechnet für kitty und die Vorschau in den Einstellungen.
Singleton {
    id: wurzel

    property var liste: []
    readonly property var aktuell: liste.find(x => x.id === Einstellungen.wert("terminal.farben", "orchard")) ?? liste[0] ?? null
    readonly property var farben: aktuell ? seite(aktuell) : null

    // Hell oder dunkel wie die Oberfläche oder fest gewählt; manche Schemata haben nur eine Seite.
    readonly property string helligkeit: Einstellungen.wert("terminal.helligkeit", "system")
    readonly property bool dunkel: helligkeit === "dunkel" || (helligkeit !== "hell" && Optik.dunkel)
    function seite(s) {
        const f = (dunkel ? s.dunkel : s.hell) ?? s.dunkel ?? s.hell;
        const akzent = hex(lesbar(s.id === "orchard" ? Optik.akzent : Qt.color(f.farben[4]), f));
        return {
            grund: f.grund,
            text: f.text,
            farben: f.farben,
            akzent: akzent,
            aufAkzent: kontrast(akzent, "#101114") > kontrast(akzent, "#ffffff") ? "#101114" : "#ffffff",
            flaeche: hex(mische(f.grund, f.text, licht(f.grund) < 0.2 ? 0.12 : 0.08))
        };
    }
    // Zur Schriftfarbe hin schieben, bis der Akzent auch als Text gut zu lesen ist.
    function lesbar(c, f) {
        let n = c;
        for (let i = 1; i <= 20 && kontrast(n, f.grund) < 4.5; i++)
            n = mische(c, f.text, i / 20);
        return n;
    }
    function mische(a, b, t) {
        const p = Qt.color(a), q = Qt.color(b);
        return Qt.rgba(p.r + (q.r - p.r) * t, p.g + (q.g - p.g) * t, p.b + (q.b - p.b) * t, 1);
    }
    function licht(farbe) {
        const c = Qt.color(farbe);
        const k = v => v <= 0.03928 ? v / 12.92 : Math.pow((v + 0.055) / 1.055, 2.4);
        return 0.2126 * k(c.r) + 0.7152 * k(c.g) + 0.0722 * k(c.b);
    }
    function kontrast(a, b) {
        const x = licht(a), y = licht(b);
        return (Math.max(x, y) + 0.05) / (Math.min(x, y) + 0.05);
    }
    function hex(c) {
        const h = v => Math.round(v * 255).toString(16).padStart(2, "0");
        return "#" + h(c.r) + h(c.g) + h(c.b);
    }

    FileView {
        path: Quickshell.shellPath("terminal/farben.json")
        blockLoading: true
        Component.onCompleted: wurzel.liste = JSON.parse(text())
    }
}
