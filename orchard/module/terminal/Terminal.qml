import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste

// Schreibt die Terminal-Einstellungen für kitty nach ~/.config/orchard/kitty/kitty.conf und lässt
// offene Terminals sie sofort übernehmen. Eigene Zeilen in ~/.config/kitty/kitty.conf gewinnen.
// In die Datei kommen nur geprüfte Werte: Ein Zeilenumbruch in einer Einstellung wäre sonst ein Befehl für kitty.
Scope {
    id: wurzel

    readonly property string ordner: Einstellungen.ordner + "/kitty"
    property var schemata: []
    property bool fastfetch: false
    readonly property var pfad: /^\/[A-Za-z0-9._+\/-]+$/
    readonly property string wunschShell: passt(Einstellungen.wert("terminal.shell", ""), pfad)
    property string shell: "" // erst, wenn es das Programm wirklich gibt; sonst ginge kein Terminal mehr auf
    property bool _bereit: false
    readonly property string begruessung: Einstellungen.wert("terminal.begruessung", "aus")

    function zahl(name, ersatz, von, bis) {
        const v = Number(Einstellungen.wert("terminal." + name, ersatz));
        return Number(Math.max(von, Math.min(bis, isFinite(v) ? v : ersatz)).toFixed(2));
    }
    function eins(name, erlaubt) {
        const v = Einstellungen.wert("terminal." + name, erlaubt[0]);
        return erlaubt.indexOf(v) >= 0 ? v : erlaubt[0];
    }
    function janein(name, ersatz) {
        return Einstellungen.wert("terminal." + name, ersatz) === true;
    }
    function passt(wert, muster) {
        return typeof wert === "string" && wert.length < 200 && muster.test(wert) ? wert : "";
    }

    readonly property string inhalt: {
        const z = ["# Von Orchard geschrieben, Änderungen hier gehen verloren.", "# Eigenes gehört nach ~/.config/kitty/kitty.conf und hat Vorrang."];
        const schrift = passt(Einstellungen.wert("terminal.schrift", "JetBrainsMono Nerd Font"), /^[A-Za-z0-9\u00c0-\u024f][A-Za-z0-9\u00c0-\u024f ._+-]*$/);
        z.push("font_family " + (schrift || "monospace"));
        z.push("font_size " + zahl("schriftGroesse", 12, 6, 40));
        z.push("modify_font cell_height " + zahl("zeilenhoehe", 100, 80, 200) + "%");

        const wahl = Einstellungen.wert("terminal.farben", "orchard");
        const s = schemata.find(x => x.id === wahl) ?? schemata[0];
        if (s) {
            const f = (Optik.dunkel ? s.dunkel : s.hell) ?? s.dunkel ?? s.hell;
            const akzent = s.id === "orchard" ? Optik.akzent : Qt.color(f.farben[4]);
            const aufAkzent = s.id === "orchard" ? Optik.aufAkzent : Qt.color(f.grund);
            z.push("foreground " + f.text, "background " + f.grund);
            z.push("cursor " + hex(akzent), "cursor_text_color " + hex(aufAkzent), "url_color " + f.farben[4]);
            z.push("selection_background " + hex(akzent), "selection_foreground " + hex(aufAkzent));
            z.push("active_tab_background " + hex(akzent), "active_tab_foreground " + hex(aufAkzent), "active_tab_font_style bold");
            z.push("inactive_tab_background " + f.grund, "inactive_tab_foreground " + f.text, "tab_bar_background " + f.grund);
            f.farben.forEach((c, i) => z.push("color" + i + " " + c));
        }

        const deckung = zahl("deckkraft", 100, 30, 100) / 100;
        z.push("background_opacity " + deckung, "dynamic_background_opacity yes");
        z.push("background_blur " + (janein("weichzeichnen", true) && deckung < 1 ? 24 : 0));
        z.push("window_padding_width " + zahl("innenabstand", 10, 0, 60));
        z.push("cursor_shape " + { strich: "beam", block: "block", unterstrich: "underline" }[eins("zeiger", ["strich", "block", "unterstrich"])]);
        z.push("cursor_blink_interval " + (janein("blinken", false) ? "-1" : "0"));
        // kitty ändert die Zeigerform sonst am Prompt von selbst.
        z.push("shell_integration no-cursor");

        const reiter = eins("reiter", ["oben", "unten", "aus"]);
        z.push("tab_bar_edge " + (reiter === "unten" ? "bottom" : "top"));
        z.push("tab_bar_style " + (reiter === "aus" ? "hidden" : { schlicht: "separator", verlauf: "fade", schraeg: "slant", pfeile: "powerline" }[eins("reiterStil", ["schlicht", "verlauf", "schraeg", "pfeile"])]));
        z.push("scrollback_lines " + Math.round(zahl("verlauf", 5000, 0, 200000)));
        z.push("enable_audio_bell " + (janein("glocke", false) ? "yes" : "no"));
        z.push("copy_on_select " + (janein("auswahlKopiert", false) ? "clipboard" : "no"));

        if (begruessung === "info" && fastfetch)
            z.push("shell kitten run-shell --shell=" + (shell || passt(Quickshell.env("SHELL"), pfad) || "/bin/bash") + " fastfetch");
        else if (shell !== "")
            z.push("shell " + shell);

        // Als Muster statt als fester Pfad: fehlt die Datei, bleibt kitty still.
        z.push("globinclude ../../kitty/kitty.conf");
        return z.join("\n") + "\n";
    }
    function hex(c) {
        const h = v => Math.round(v * 255).toString(16).padStart(2, "0");
        return "#" + h(c.r) + h(c.g) + h(c.b);
    }

    onInhaltChanged: if (_bereit)
        spaeter.restart()
    onBegruessungChanged: if (begruessung === "info")
        sucht.running = true

    // Regler und Bildwechsel ändern vieles kurz hintereinander: einmal schreiben genügt.
    Timer {
        id: spaeter
        interval: 500
        onTriggered: {
            if (wurzel.inhalt !== datei.text())
                datei.setText(wurzel.inhalt);
        }
    }
    FileView {
        path: Quickshell.shellPath("terminal/farben.json")
        blockLoading: true
        Component.onCompleted: wurzel.schemata = JSON.parse(text())
    }
    Process {
        running: true
        command: ["mkdir", "-p", "-m", "700", wurzel.ordner]
        onExited: {
            datei.path = wurzel.ordner + "/kitty.conf";
            wurzel._bereit = true;
            if (wurzel.begruessung === "info")
                sucht.running = true;
            spaeter.restart();
        }
    }
    onWunschShellChanged: pruefeShell()
    function pruefeShell() {
        shell = "";
        if (wunschShell === "" || shellPruefer.running)
            return; // läuft sie noch, prüft sie danach den neuen Wert
        shellPruefer.geprueft = wunschShell;
        shellPruefer.command = ["sh", "-c", '[ -f "$1" ] && [ -x "$1" ]', "sh", wunschShell];
        shellPruefer.running = true;
    }
    Component.onCompleted: pruefeShell()
    Process {
        id: shellPruefer
        property string geprueft: ""
        onExited: code => {
            if (geprueft !== wurzel.wunschShell)
                Qt.callLater(wurzel.pruefeShell);
            else if (code === 0)
                wurzel.shell = geprueft;
        }
    }
    Process {
        id: sucht
        command: ["sh", "-c", "command -v fastfetch"]
        onExited: code => wurzel.fastfetch = code === 0
    }
    FileView {
        id: datei
        blockLoading: true
        atomicWrites: true
        printErrors: false
        onSaved: Quickshell.execDetached(["pkill", "-USR1", "-x", "kitty"])
        onSaveFailed: console.warn("kitty.conf lässt sich nicht schreiben:", path)
    }
}
