import QtQuick
import Quickshell
import qs.dienste

// Rechnet die Einstellungen in den Inhalt der kitty.conf um.
// Hinein kommen nur geprüfte Werte: Ein Zeilenumbruch in einer Einstellung wäre sonst ein Befehl für kitty.
QtObject {
    id: wurzel

    property string shell: "" // geprüfter Pfad, leer: die des Systems
    property string art: "" // zsh oder bash: mit Orchards Einrichtung, leer: ohne alles
    readonly property var pfad: /^\/[A-Za-z0-9._+\/-]+$/
    readonly property string beigaben: passt(Quickshell.shellPath("terminal"), pfad)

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

    // Für zsh und bash: einfache Zeilen name=wert, die nur gelesen und nie ausgeführt werden.
    readonly property string prompt: eins("prompt", ["pillen", "zeilen", "schlicht", "eigen"])
    readonly property string werte: ["prompt=" + prompt, "gruss=" + eins("begruessung", ["klein", "info", "aus"]), "hilfen=" + (janein("hilfen", true) ? 1 : 0), "einfuegen=" + (janein("einfuegenWarnung", true) ? 1 : 0), "links=" + (janein("links", true) ? 1 : 0), "einprozess=" + (janein("einProzess", true) ? 1 : 0), "sprache=" + (Sprache.deutsch ? "de" : "en")].join("\n") + "\n"

    // Die Befehlspalette ist eine Überlagerung über dem Fenster darunter; nur sie darf kitty kurz steuern.
    function palette(modus) {
        return "launch --type=overlay --allow-remote-control --cwd=current --title=" + Sprache.t("Befehle", "Commands") + " sh " + beigaben + "/palette.sh @active-kitty-window-id " + modus;
    }

    readonly property var tasten: [
        ["ctrl+shift+t", "new_tab_with_cwd"],
        ["ctrl+shift+enter", "launch --location=split --cwd=current"],
        ["ctrl+shift+d", "launch --location=vsplit --cwd=current"],
        ["ctrl+shift+b", "launch --location=hsplit --cwd=current"],
        ["ctrl+shift+left", "neighboring_window left"],
        ["ctrl+shift+right", "neighboring_window right"],
        ["ctrl+shift+up", "neighboring_window up"],
        ["ctrl+shift+down", "neighboring_window down"],
        ["ctrl+shift+m", "toggle_layout stack"],
        ["ctrl+shift+f", "search_scrollback"],
        ["ctrl+shift+n", "new_os_window_with_cwd"],
        ["ctrl+shift+l", "clear_terminal to_cursor_scroll active"],
        ["ctrl+shift+o", "kitten hints --type path"],
        ["f11", "toggle_fullscreen"],
        ["ctrl+plus", "change_font_size all +1.0"],
        ["ctrl+equal", "change_font_size all +1.0"],
        ["ctrl+kp_add", "change_font_size all +1.0"],
        ["ctrl+minus", "change_font_size all -1.0"],
        ["ctrl+kp_subtract", "change_font_size all -1.0"],
        ["ctrl+0", "change_font_size all 0"]
    ].concat([1, 2, 3, 4, 5, 6, 7, 8, 9].map(n => ["alt+" + n, "goto_tab " + n]), beigaben === "" ? [["ctrl+shift+p", "command_palette"]] : [
        // Ohne die Pfad-Kürzel Strg+Umschalt+P>…: Pfade gibt es über Strg+Umschalt+O und in der Palette.
        ["ctrl+shift+p", palette("alles")],
        ["ctrl+shift+s", palette("schnell")],
        ["ctrl+shift+alt+t", palette("titel")]
    ])

    // Angeklickte Dateien und Ordner (aus ls, ll, Links in der Ausgabe): Ordner als Reiter, Text im Editor, Bilder
    // gleich im Terminal. Alles andere öffnet das System mit dem passenden Programm.
    readonly property string oeffnen: beigaben === "" ? "" : ["# Von Orchard geschrieben: was ein Klick auf eine Datei im Terminal tut.", "",
        "protocol file", "mime inode/directory", "action launch --type=tab --cwd=$FILE_PATH", "",
        "protocol file", "mime image/*", "action launch --type=overlay kitten icat --hold -- $FILE_PATH", "",
        "protocol file", "mime text/*", "action launch --type=overlay sh " + beigaben + "/bearbeite.sh $FILE_PATH", "",
        "protocol file", "ext sh,bash,zsh,py,js,ts,json,toml,yaml,yml,ini,conf,cfg,lua,qml,c,h,cpp,rs,go,md,txt,log,csv,service,desktop", "action launch --type=overlay sh " + beigaben + "/bearbeite.sh $FILE_PATH", ""].join("\n")

    readonly property string inhalt: {
        const z = ["# Von Orchard geschrieben, Änderungen hier gehen verloren.", "# Eigenes gehört nach ~/.config/kitty/kitty.conf und hat Vorrang."];
        const schrift = passt(Einstellungen.wert("terminal.schrift", "JetBrainsMono Nerd Font"), /^[A-Za-z0-9\u00c0-\u024f][A-Za-z0-9\u00c0-\u024f ._+-]*$/);
        z.push("font_family " + (schrift || "monospace"));
        z.push("font_size " + zahl("schriftGroesse", 12, 6, 40));
        z.push("modify_font cell_height " + zahl("zeilenhoehe", 105, 80, 200) + "%");

        const f = Schema.farben;
        if (f) {
            z.push("foreground " + f.text, "background " + f.grund);
            z.push("cursor " + f.akzent, "cursor_text_color " + f.aufAkzent, "url_color " + f.akzent);
            z.push("selection_background " + f.akzent, "selection_foreground " + f.aufAkzent);
            z.push("active_tab_background " + f.akzent, "active_tab_foreground " + f.aufAkzent, "active_tab_font_style bold");
            z.push("inactive_tab_background " + f.flaeche, "inactive_tab_foreground " + f.text, "inactive_tab_font_style normal", "tab_bar_background none");
            z.push("active_border_color " + f.akzent, "inactive_border_color " + f.flaeche);
            f.farben.forEach((c, i) => z.push("color" + i + " " + c));
            // Eigene Plätze für Prompt, fzf und Menüs (siehe terminal/gemeinsam.sh).
            z.push("color17 " + f.akzent, "color18 " + f.aufAkzent, "color19 " + f.flaeche);
        }

        const deckung = zahl("deckkraft", 88, 30, 100) / 100;
        z.push("background_opacity " + deckung, "dynamic_background_opacity yes");
        z.push("background_blur " + (janein("weichzeichnen", true) && deckung < 1 ? 24 : 0));
        z.push("window_padding_width " + zahl("innenabstand", 14, 0, 60));
        z.push("cursor_shape " + { strich: "beam", block: "block", unterstrich: "underline" }[eins("zeiger", ["strich", "block", "unterstrich"])]);
        z.push("cursor_beam_thickness 1.8", "cursor_blink_interval " + (janein("blinken", false) ? "-1" : "0"));
        // Kurze Leuchtspur bei großen Sprüngen des Zeigers; aus, wenn Bewegung aus ist.
        z.push("cursor_trail " + (janein("zeigerSpur", true) && Bewegung.an ? 8 : 0), "cursor_trail_decay 0.08 0.28", "cursor_trail_start_threshold 3");
        // kitty ändert die Zeigerform sonst am Prompt von selbst.
        z.push("shell_integration no-cursor");

        const reiter = eins("reiter", ["oben", "unten", "aus"]);
        z.push("tab_bar_edge " + (reiter === "unten" ? "bottom" : "top"));
        z.push("tab_bar_style " + (reiter === "aus" ? "hidden" : { pillen: "custom", schlicht: "separator", verlauf: "fade", schraeg: "slant", pfeile: "powerline" }[eins("reiterStil", ["pillen", "schlicht", "verlauf", "schraeg", "pfeile"])]));
        z.push("tab_bar_margin_width 12", "tab_bar_margin_height " + (reiter === "unten" ? "4 10" : "10 0"), "tab_bar_align left");

        z.push("enabled_layouts splits,stack", "window_border_width 1pt", "draw_minimal_borders yes");
        z.push("scrollback_lines " + Math.round(zahl("verlauf", 10000, 0, 200000)));
        // Schmaler runder Rollbalken, nur beim Zurückrollen oder unter der Maus.
        z.push("scrollbar " + (janein("rollbalken", true) ? "scrolled-or-hovered" : "never"), "scrollbar_width 0.4", "scrollbar_hover_width 0.9", "scrollbar_radius 0.5", "scrollbar_handle_opacity 0.55");
        if (f)
            z.push("scrollbar_handle_color " + f.akzent);
        // Links nur beim Überfahren unterstreichen; mehrzeiliges und sehr großes Einfügen fragt nach (siehe auch .zshrc).
        z.push("underline_hyperlinks hover", "url_style straight", "paste_actions quote-urls-at-prompt,confirm,confirm-if-large");
        // Fragt beim Schließen nur, wenn darin noch etwas läuft. Kein Nachsehen nach neuen Versionen im Netz.
        z.push("confirm_os_window_close -1", "update_check_interval 0");
        z.push("enable_audio_bell " + (janein("glocke", false) ? "yes" : "no"));
        z.push("copy_on_select " + (janein("auswahlKopiert", false) ? "clipboard" : "no"));
        // Meldung, wenn ein langer Befehl fertig ist, während man woanders arbeitet.
        const ab = Math.round(zahl("meldungAb", 20, 5, 600));
        z.push("notify_on_cmd_finish " + (!janein("meldung", true) ? "never" : beigaben === "" ? "unfocused " + ab : "unfocused " + ab + " command sh " + beigaben + "/fertig.sh %s %c"));
        for (const t of tasten)
            z.push("map " + t[0] + " " + t[1]);

        if (shell !== "") {
            if (art === "zsh" && beigaben !== "")
                z.push("env ZDOTDIR=" + beigaben + "/zsh");
            z.push("shell " + shell + (art === "bash" && beigaben !== "" ? " --rcfile " + beigaben + "/bash/bashrc" : ""));
        }

        // Als Muster statt als fester Pfad: fehlt die Datei, bleibt kitty still.
        z.push("globinclude ../../kitty/kitty.conf");
        return z.join("\n") + "\n";
    }
}
