import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Widgets
import qs.dienste
import qs.bausteine
import "../gemeinsam" as G

// Was beim Anmelden startet (XDG-Autostart). Ausschalten legt eine eigene Kopie mit Hidden=true
// in ~/.config/autostart an; die Datei des Systems bleibt unberührt.
Item {
    id: wurzel

    readonly property string eigenerOrdner: (Quickshell.env("XDG_CONFIG_HOME") || Quickshell.env("HOME") + "/.config") + "/autostart"
    property var eintraege: [] // [{ datei, name, symbol, an, eigen, system, text }]
    property bool waehlt: false

    Component.onCompleted: lies()
    function lies() {
        leser.running = true;
    }

    // [Desktop Entry] lesen: nur dieser Abschnitt zählt.
    function felder(text) {
        const f = {};
        let drin = false;
        for (const z of text.split("\n")) {
            if (/^\s*\[/.test(z)) {
                drin = z.trim() === "[Desktop Entry]";
                continue;
            }
            const m = /^([A-Za-z0-9-]+(?:\[[^\]]+\])?)\s*=\s*(.*)$/.exec(z);
            if (drin && m && f[m[1]] === undefined)
                f[m[1]] = m[2];
        }
        return f;
    }
    function lokal(f, k) {
        const s = Sprache.deutsch ? "de" : "en";
        return f[k + "[" + s + "]"] ?? f[k + "[" + s + "_" + (s === "de" ? "DE" : "GB") + "]"] ?? f[k] ?? "";
    }
    function an(f) {
        return f.Hidden !== "true" && f["X-GNOME-Autostart-enabled"] !== "false";
    }
    // Nur für andere Oberflächen gedacht: lässt sich hier nicht einschalten.
    function fremd(f) {
        const liste = k => (f[k] ?? "").split(";").filter(x => x !== "");
        return liste("OnlyShowIn").length > 0 && liste("OnlyShowIn").indexOf("Hyprland") < 0 || liste("NotShowIn").indexOf("Hyprland") >= 0;
    }
    function setze(text, k, w) {
        // Im Abschnitt [Desktop Entry] ersetzen oder anhängen; alles andere bleibt Zeile für Zeile.
        const z = text.split("\n");
        let drin = false, gesetzt = false, ende = -1;
        for (let i = 0; i < z.length; i++) {
            if (/^\s*\[/.test(z[i])) {
                if (drin && ende < 0)
                    ende = i;
                drin = z[i].trim() === "[Desktop Entry]";
                continue;
            }
            if (drin && new RegExp("^" + k + "\\s*=").test(z[i])) {
                if (w === null)
                    z.splice(i--, 1);
                else if (!gesetzt)
                    z[i] = k + "=" + w;
                gesetzt = true;
            }
        }
        if (!gesetzt && w !== null) {
            let i = ende >= 0 ? ende : z.length;
            while (i > 0 && z[i - 1].trim() === "")
                i--;
            z.splice(i, 0, k + "=" + w);
        }
        return z.join("\n");
    }
    function schalte(e) {
        let t = e.text;
        if (e.an)
            t = setze(t, "Hidden", "true");
        else {
            t = setze(t, "Hidden", null);
            if (felder(t)["X-GNOME-Autostart-enabled"] === "false")
                t = setze(t, "X-GNOME-Autostart-enabled", "true");
        }
        schreibe(e.datei, t.endsWith("\n") ? t : t + "\n");
    }
    function entferne(e) {
        Quickshell.execDetached(["rm", "-f", "--", eigenerOrdner + "/" + e.datei]);
        Qt.callLater(lies);
    }
    // Wie in Desktop-Dateien: jedes Wort in Anführungszeichen, Sonderzeichen geschützt.
    function exec(befehl) {
        return befehl.map(w => /^[A-Za-z0-9_\/.:=+-]+$/.test(w) ? w : "\"" + w.replace(/[\\"`$]/g, z => "\\\\" + z) + "\"").join(" ").replace(/%/g, "%%");
    }
    function dazu(p) {
        const datei = (p.id || p.name).replace(/[^A-Za-z0-9._-]/g, "-") + ".desktop";
        schreibe(datei, "[Desktop Entry]\nType=Application\nName=" + p.name + "\nIcon=" + (p.icon || "") + "\nExec=" + exec(p.command) + "\n");
        waehlt = false;
    }
    function schreibe(datei, text) {
        schreiber.text = text;
        schreiber.command = ["sh", "-c", "mkdir -p \"$1\" && cat > \"$1/.$2.neu\" && mv -f \"$1/.$2.neu\" \"$1/$2\"", "sh", eigenerOrdner, datei];
        schreiber.running = true;
    }

    Process {
        id: leser
        command: ["sh", "-c", "for d in /etc/xdg/autostart \"$1\"; do for f in \"$d\"/*.desktop; do [ -f \"$f\" ] && printf '\\036%s\\037' \"$f\" && head -c 20000 \"$f\"; done; done", "sh", wurzel.eigenerOrdner]
        stdout: StdioCollector {
            onStreamFinished: {
                const e = {};
                for (const teil of text.split("\x1e").slice(1)) {
                    const [pfad, inhalt] = teil.split("\x1f");
                    const datei = pfad.slice(pfad.lastIndexOf("/") + 1), eigen = pfad.startsWith(wurzel.eigenerOrdner + "/");
                    e[datei] = Object.assign(e[datei] ?? { system: false }, eigen ? { eigen: true, text: inhalt } : { system: true, text: e[datei]?.eigen ? e[datei].text : inhalt });
                    if (!eigen && e[datei].eigen === undefined)
                        e[datei].eigen = false;
                }
                const l = [];
                for (const d in e) {
                    const f = wurzel.felder(e[d].text);
                    if (f.Type && f.Type !== "Application")
                        continue;
                    l.push({ datei: d, name: wurzel.lokal(f, "Name") || d, kommentar: wurzel.fremd(f) ? Sprache.t("Nur für andere Oberflächen", "Only for other desktops") : wurzel.lokal(f, "Comment"), symbol: f.Icon ?? "", an: wurzel.an(f) && !wurzel.fremd(f), fremd: wurzel.fremd(f), eigen: e[d].eigen, system: e[d].system, text: e[d].text });
                }
                wurzel.eintraege = l.sort((a, b) => a.fremd - b.fremd || a.name.localeCompare(b.name));
            }
        }
    }
    Process {
        id: schreiber
        property string text: ""
        stdinEnabled: true
        onStarted: {
            write(text);
            stdinEnabled = false;
        }
        onExited: {
            stdinEnabled = true;
            wurzel.lies();
        }
    }

    Schrift {
        x: 24
        y: 6
        width: parent.width - 200
        text: Sprache.t("Startet beim Anmelden", "Starts when you log in")
        stufe: "ueberschrift"
    }
    Knopf {
        anchors.right: parent.right
        anchors.rightMargin: 24
        y: 0
        symbol: "add"
        text: Sprache.t("Programm", "Program")
        onGedrueckt: {
            wurzel.waehlt = true;
            auswahlSuche.text = "";
            auswahlSuche.feld.forceActiveFocus();
        }
    }
    // Leerzustand nur bauen, wenn er gebraucht wird (spart Speicher)
    Loader {
        anchors.centerIn: parent
        active: wurzel.eintraege.length === 0
        sourceComponent: G.Leer {
            width: Math.min(380, wurzel.width - 48)
            symbol: "rocket_launch"
            titel: Sprache.t("Nichts startet von selbst", "Nothing starts by itself")
            text: Sprache.t("Programme, die hier stehen, öffnen sich beim Anmelden. Weniger davon heißt: schneller bereit und mehr Speicher frei.", "Programs listed here open when you log in. Fewer of them means ready sooner and more memory free.")
            knopf: Sprache.t("Programm hinzufügen", "Add program")
            knopfSymbol: "add"
            onGedrueckt: {
                wurzel.waehlt = true;
                auswahlSuche.text = "";
                auswahlSuche.feld.forceActiveFocus();
            }
        }
    }
    // Die Karte ist so hoch wie ihre Einträge (höchstens bis unten), statt einer großen leeren Fläche.
    Karte {
        visible: wurzel.eintraege.length > 0
        x: 24
        y: 48
        width: parent.width - 48
        height: Math.min(parent.height - y - 24, wurzel.eintraege.length * 56 + 12)
        radius: Optik.kartenRundung + 4
        ListView {
            anchors.fill: parent
            anchors.margins: 6
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: wurzel.eintraege
            delegate: Item {
                id: zeile
                required property var modelData
                width: ListView.view.width
                height: 56
                HoverHandler {
                    id: zeiger
                }
                Rectangle {
                    anchors.fill: parent
                    anchors.margins: 1
                    radius: Optik.kartenRundung
                    color: zeiger.hovered ? Optik.beruehrt : "transparent"
                }
                IconImage {
                    x: 12
                    anchors.verticalCenter: parent.verticalCenter
                    implicitSize: 30
                    source: Quickshell.iconPath(zeile.modelData.symbol || "application-x-executable", "application-x-executable")
                    opacity: zeile.modelData.an ? 1 : 0.5
                }
                Column {
                    x: 54
                    width: parent.width - x - 120
                    anchors.verticalCenter: parent.verticalCenter
                    Schrift {
                        width: parent.width
                        text: zeile.modelData.name
                        font.weight: Font.Medium
                        leise: !zeile.modelData.an
                    }
                    Schrift {
                        width: parent.width
                        visible: text !== ""
                        text: zeile.modelData.kommentar
                        stufe: "klein"
                    }
                }
                Knopf {
                    visible: zeile.modelData.eigen && !zeile.modelData.system
                    anchors.right: schalter.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    flach: true
                    symbol: "delete"
                    opacity: zeiger.hovered || activeFocus ? 1 : 0
                    Accessible.name: Sprache.t("Entfernen", "Remove")
                    onGedrueckt: wurzel.entferne(zeile.modelData)
                }
                Schalter {
                    id: schalter
                    anchors.right: parent.right
                    anchors.rightMargin: 14
                    anchors.verticalCenter: parent.verticalCenter
                    an: zeile.modelData.an
                    enabled: !zeile.modelData.fremd
                    name: zeile.modelData.name
                    onUmgeschaltet: wurzel.schalte(zeile.modelData)
                }
            }
        }
    }

    Schrift {
        visible: wurzel.eintraege.length > 0
        x: 28
        y: 48 + Math.min(parent.height - 72, wurzel.eintraege.length * 56 + 12) + 10
        width: parent.width - 56
        stufe: "klein"
        wrapMode: Text.Wrap
        text: Sprache.t("Ausschalten legt eine eigene Kopie in deinem Autostart-Ordner an – die Datei des Systems bleibt unberührt. Jedes Programm weniger heißt: schneller bereit, mehr Speicher frei.", "Turning off creates your own copy in your autostart folder – the system file stays untouched. Every program less means: ready sooner, more memory free.")
    }

    // Programm auswählen
    Rectangle {
        anchors.fill: parent
        visible: wurzel.waehlt
        color: Qt.rgba(0, 0, 0, 0.45)
        MouseArea {
            anchors.fill: parent
            onClicked: wurzel.waehlt = false
            onWheel: w => w.accepted = true
        }
        Rectangle {
            anchors.centerIn: parent
            width: Math.min(460, parent.width - 40)
            height: Math.min(520, parent.height - 40)
            radius: Optik.rundung
            color: Optik.dunkel ? Qt.tint(Rahmen.inhalt, Qt.rgba(1, 1, 1, 0.06)) : Rahmen.inhalt
            border.width: 1
            border.color: Optik.linie
            MouseArea {
                anchors.fill: parent
            }
            Suchfeld {
                id: auswahlSuche
                x: 16
                y: 16
                width: parent.width - 32
                hinweis: Sprache.t("Welches Programm?", "Which program?")
                Keys.onEscapePressed: wurzel.waehlt = false
                onAngenommen: if (auswahl.count > 0)
                    wurzel.dazu(auswahl.model[0])
            }
            ListView {
                id: auswahl
                anchors {
                    fill: parent
                    topMargin: 64
                    margins: 10
                }
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                model: Programme.alle.filter(p => auswahlSuche.text === "" || p.name.toLowerCase().includes(auswahlSuche.text.toLowerCase()))
                delegate: Item {
                    required property var modelData
                    width: ListView.view.width
                    height: 42
                    Rectangle {
                        anchors.fill: parent
                        radius: 10
                        color: m.containsMouse ? Optik.beruehrt : "transparent"
                    }
                    IconImage {
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        implicitSize: 24
                        source: Programme.symbol(modelData)
                    }
                    Schrift {
                        x: 44
                        width: parent.width - 54
                        anchors.verticalCenter: parent.verticalCenter
                        text: modelData.name
                    }
                    MouseArea {
                        id: m
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: wurzel.dazu(modelData)
                    }
                }
            }
        }
    }
}
