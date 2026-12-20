import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste

// Welche Bilder gibt es? Sucht im Ordner, filtert und kennt die Grundfarbe jedes Bildes.
Scope {
    id: wurzel

    property bool aktiv: false // nur dann werden neue Bilder nach Farbe sortiert
    property string frage: ""
    property string filter: "alle" // "alle", "favoriten"
    property string farbe: ""
    property string unterordner: "" // "" = alle
    property var alle: []
    property bool laedt: false
    property var farben: ({}) // Pfad → Name der Farbe
    readonly property string ordner: Bild.pfad(Einstellungen.wert("bild.ordner", "~/Pictures/Wallpapers")).replace(/\/+$/, "")
    readonly property var favoriten: Einstellungen.wert("bild.favoriten", [])
    readonly property var unterordnerListe: [...new Set(alle.map(teilordner))].filter(o => o !== "").sort((a, b) => a.localeCompare(b))
    readonly property var gezeigt: {
        const t = frage.trim().toLowerCase();
        return alle.filter(p => (filter === "alle" || favoriten.indexOf(p) >= 0) && (farbe === "" || farben[p] === farbe) && (unterordner === "" || teilordner(p) === unterordner) && (t === "" || p.slice(ordner.length).toLowerCase().includes(t)));
    }
    readonly property var arten: [
        { id: "rot", farbe: "#f2503f", de: "Rot", en: "Red" },
        { id: "orange", farbe: "#ff9a2e", de: "Orange", en: "Orange" },
        { id: "gelb", farbe: "#ffd633", de: "Gelb", en: "Yellow" },
        { id: "gruen", farbe: "#3ecb5a", de: "Grün", en: "Green" },
        { id: "blau", farbe: "#2f8dff", de: "Blau", en: "Blue" },
        { id: "violett", farbe: "#9352f0", de: "Violett", en: "Purple" },
        { id: "rosa", farbe: "#ff6fb5", de: "Rosa", en: "Pink" },
        { id: "grau", farbe: "#a9abb2", de: "Grau", en: "Grey" }
    ]
    signal gelesen

    function lies() {
        laedt = true;
        suche.running = true;
    }
    function name(p) {
        return (p ?? "").split("/").pop().replace(/\.[^.]*$/, "").replace(/[_-]+/g, " ");
    }
    function teilordner(p) {
        const t = p.slice(ordner.length + 1).split("/");
        return t.length > 1 ? t[0] : "";
    }
    function nimm(p) {
        if (!p)
            return;
        Bild.kaputt = "";
        Einstellungen.setze("bild.datei", p);
    }
    function favorit(p) {
        if (!p)
            return;
        const l = favoriten.filter(f => f !== p);
        if (l.length === favoriten.length)
            l.push(p);
        Einstellungen.setze("bild.favoriten", l);
    }
    function _art(c) {
        const g = c.hsvHue * 360;
        return g < 14 || g >= 345 ? "rot" : g < 42 ? "orange" : g < 68 ? "gelb" : g < 165 ? "gruen" : g < 255 ? "blau" : g < 292 ? "violett" : "rosa";
    }

    Process {
        id: suche
        command: ["find", "-L", wurzel.ordner, "-maxdepth", "4", "-type", "f", "(", "-iname", "*.jpg", "-o", "-iname", "*.jpeg", "-o", "-iname", "*.png", "-o", "-iname", "*.webp", ")", "-not", "-path", "*/.*"]
        stdout: StdioCollector {
            onStreamFinished: {
                wurzel.alle = text.split("\n").filter(p => p !== "").sort((a, b) => a.localeCompare(b));
                wurzel.laedt = false;
                if (wurzel.unterordnerListe.indexOf(wurzel.unterordner) < 0)
                    wurzel.unterordner = "";
                wurzel.gelesen();
                messer.weiter();
            }
        }
    }

    // Ein Bild nach dem anderen, im Hintergrund und nur einmal: Das Ergebnis steht in einer Datei.
    onAktivChanged: if (aktiv)
        messer.weiter()
    else
        merke()
    function merke() {
        geduld.stop();
        if (messer.neu === 0)
            return;
        messer.neu = 0;
        farben = Object.assign({}, farben);
        datei.setText(JSON.stringify(farben));
    }
    ColorQuantizer {
        id: messer
        property int neu: 0
        property string pfad: ""
        depth: 3
        rescaleSize: 48
        function weiter() {
            pfad = wurzel.aktiv ? wurzel.alle.find(p => wurzel.farben[p] === undefined) ?? "" : "";
            if (pfad === "")
                wurzel.merke();
            else {
                geduld.restart();
                source = Bild.url(pfad);
            }
        }
        onColorsChanged: {
            if (!geduld.running || colors.length === 0)
                return;
            const summe = {};
            let bunt = 0, beste = "grau";
            for (const c of colors) {
                const g = c.hsvSaturation * c.hsvSaturation * (0.25 + c.hsvValue);
                const a = wurzel._art(c);
                summe[a] = (summe[a] ?? 0) + g;
                bunt += g;
                if (beste === "grau" || summe[a] > summe[beste])
                    beste = a;
            }
            fertig(bunt / colors.length < 0.035 ? "grau" : beste);
        }
        function fertig(farbe) {
            geduld.stop();
            wurzel.farben[pfad] = farbe;
            // Nicht nach jedem Bild neu filtern.
            if (++neu % 12 === 0)
                wurzel.farben = Object.assign({}, wurzel.farben);
            pause.restart();
        }
    }
    Timer {
        // Ein kaputtes Bild meldet sich nie.
        id: geduld
        interval: 8000
        onTriggered: messer.fertig("grau")
    }
    Timer {
        id: pause
        interval: 30
        onTriggered: messer.weiter()
    }
    FileView {
        id: datei
        path: Einstellungen.zustandOrdner + "/bildfarben.json"
        blockLoading: true
        atomicWrites: true
        printErrors: false
        Component.onCompleted: {
            try {
                wurzel.farben = JSON.parse(text()) ?? {};
            } catch (e) {}
        }
    }
}
