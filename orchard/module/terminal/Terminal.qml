import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste

// Legt die Einrichtung des Terminals in ~/.config/orchard ab und lässt offene Terminals sie sofort übernehmen:
// kitty/kitty.conf, kitty/tab_bar.py und kitty/open-actions.conf (Klick auf Dateien), terminal/starship.toml (Prompt) und terminal/werte (für zsh und bash).
// Eigene Zeilen in ~/.config/kitty/kitty.conf, ~/.zshrc und ~/.bashrc gewinnen.
Scope {
    id: wurzel

    property bool _bereit: false
    readonly property string wunsch: Einstellungen.wert("terminal.shell", "")
    // Ein eigener Pfad startet ohne Orchards Zugaben, sonst zsh und ersatzweise bash.
    readonly property var kandidaten: {
        const eigen = vorgaben.passt(wunsch, vorgaben.pfad);
        const l = eigen !== "" ? [eigen] : [];
        return l.concat(vorgaben.eins("schale", ["zsh", "bash"]) === "bash" ? [] : ["/usr/bin/zsh"], ["/usr/bin/bash"]);
    }

    Vorgaben {
        id: vorgaben
    }

    // --- Profile: je Profil eine kitty-Datei (profil-N.conf, baut auf kitty.conf auf) und ein Starter „Terminal – Name“ ---
    readonly property var profile: (Array.isArray(Einstellungen.wert("terminal.profile", [])) ? Einstellungen.wert("terminal.profile", []) : []).slice(0, 12).map((p, i) => profilDaten(p, i))
    readonly property string profilOrdner: Einstellungen.ordner + "/kitty"
    readonly property string starterOrdner: (Quickshell.env("XDG_DATA_HOME") || Quickshell.env("HOME") + "/.local/share") + "/applications"
    function einzeilig(t, laenge) {
        return String(t ?? "").replace(/[\x00-\x1f\x7f]/g, " ").trim().slice(0, laenge);
    }
    function profilDaten(p, i) {
        const name = einzeilig(p?.name, 60) || Sprache.t("Profil ", "Profile ") + (i + 1);
        const schema = Schema.liste.find(s => s.id === p?.farben) ?? null;
        const f = schema ? Schema.seite(schema) : null;
        const schrift = vorgaben.passt(einzeilig(p?.schrift, 80), /^[A-Za-z0-9\u00c0-\u024f][A-Za-z0-9\u00c0-\u024f ._+-]*$/);
        const groesse = Math.round(Number(p?.groesse) || 0);
        let ordner = einzeilig(p?.ordner, 250);
        if (ordner === "~" || ordner.startsWith("~/"))
            ordner = Quickshell.env("HOME") + ordner.slice(1);
        const befehl = einzeilig(p?.befehl, 300);
        const z = ["# Von Orchard geschrieben: Terminal-Profil „" + name + "“. Änderungen hier gehen verloren.", "include kitty.conf"];
        if (ordner.startsWith("/"))
            z.push("# ordner=" + ordner);
        if (schrift !== "")
            z.push("font_family " + schrift);
        if (groesse >= 6 && groesse <= 40)
            z.push("font_size " + groesse);
        if (f) {
            z.push("foreground " + f.text, "background " + f.grund, "cursor " + f.akzent, "cursor_text_color " + f.aufAkzent, "url_color " + f.akzent);
            z.push("selection_background " + f.akzent, "selection_foreground " + f.aufAkzent, "active_tab_background " + f.akzent, "active_tab_foreground " + f.aufAkzent);
            z.push("inactive_tab_background " + f.flaeche, "inactive_tab_foreground " + f.text, "active_border_color " + f.akzent, "inactive_border_color " + f.flaeche);
            f.farben.forEach((c, k) => z.push("color" + k + " " + c));
            z.push("color17 " + f.akzent, "color18 " + f.aufAkzent, "color19 " + f.flaeche, "scrollbar_handle_color " + f.akzent);
        }
        if (befehl !== "")
            z.push("env ORCHARD_PROFIL_BEFEHL=" + befehl);
        const starter = ["[Desktop Entry]", "Type=Application", "Name=" + Sprache.t("Terminal – ", "Terminal – ") + name, "Comment=" + Sprache.t("Terminal-Profil aus Orchard", "Terminal profile from Orchard"), "Exec=orchard-terminal profil " + (i + 1), "Icon=utilities-terminal", "Terminal=false", "Categories=System;TerminalEmulator;", "Keywords=terminal;kitty;profil;profile;", "StartupWMClass=kitty"];
        return { nummer: i + 1, conf: z.join("\n") + "\n", starter: starter.join("\n") + "\n" };
    }
    Variants {
        model: wurzel._bereit ? wurzel.profile : []
        delegate: Component {
            QtObject {
                id: profil
                required property var modelData
                property Ablage conf: Ablage {
                    path: wurzel.profilOrdner + "/profil-" + profil.modelData.nummer + ".conf"
                    Component.onCompleted: lege(profil.modelData.conf)
                }
                property Ablage starter: Ablage {
                    path: wurzel.starterOrdner + "/orchard-terminal-profil-" + profil.modelData.nummer + ".desktop"
                    Component.onCompleted: lege(profil.modelData.starter)
                }
            }
        }
    }
    // Starter gelöschter Profile wegräumen (Nummern ab der Zahl der Profile).
    onProfileChanged: if (_bereit)
        aufraeumen.restart()
    Timer {
        id: aufraeumen
        interval: 600
        onTriggered: Quickshell.execDetached(["sh", "-c", 'for f in "$1"/orchard-terminal-profil-*.desktop "$2"/profil-*.conf; do [ -e "$f" ] || continue; n=${f##*profil-}; n=${n%.*}; case $n in *[!0-9]*|"") continue;; esac; [ "$n" -gt "$3" ] && rm -f -- "$f"; done; exit 0', "sh", wurzel.starterOrdner, wurzel.profilOrdner, String(wurzel.profile.length)])
    }
    readonly property string alles: vorgaben.inhalt + vorgaben.werte
    onAllesChanged: if (_bereit)
        spaeter.restart()

    // Regler und Bildwechsel ändern vieles kurz hintereinander: einmal schreiben genügt.
    Timer {
        id: spaeter
        interval: 400
        onTriggered: {
            reiterleiste.lege(reiterVorlage.text());
            const vorlage = { pillen: pillen, zeilen: zeilen, schlicht: schlicht }[vorgaben.prompt];
            if (vorlage)
                prompt.lege(vorlage.text());
            werte.lege(vorgaben.werte);
            oeffnen.lege(vorgaben.oeffnen);
            kitty.lege(vorgaben.inhalt);
        }
    }
    FileView {
        id: reiterVorlage
        path: Quickshell.shellPath("terminal/tab_bar.py")
        blockLoading: true
    }
    FileView {
        id: pillen
        path: Quickshell.shellPath("terminal/prompt/pillen.toml")
        blockLoading: true
    }
    FileView {
        id: zeilen
        path: Quickshell.shellPath("terminal/prompt/zeilen.toml")
        blockLoading: true
    }
    FileView {
        id: schlicht
        path: Quickshell.shellPath("terminal/prompt/schlicht.toml")
        blockLoading: true
    }
    Ablage {
        id: reiterleiste
    }
    Ablage {
        id: prompt
    }
    Ablage {
        id: werte
    }
    Ablage {
        id: oeffnen
    }
    Ablage {
        id: kitty
        onSaved: Quickshell.execDetached(["pkill", "-USR1", "-x", "kitty"])
    }

    // Nur eine Shell eintragen, die es wirklich gibt; sonst ginge kein Terminal mehr auf.
    onKandidatenChanged: if (_bereit)
        pruefeShell()
    function pruefeShell() {
        if (pruefer.running)
            return; // danach wird mit dem neuen Wert noch einmal geprüft
        pruefer.geprueft = kandidaten;
        pruefer.running = true;
    }
    Process {
        id: pruefer
        property var geprueft: []
        command: ["sh", "-c", 'mkdir -p -m 700 "$1" "$2"; mkdir -p "$3"; shift 3; for s; do if [ -f "$s" ] && [ -x "$s" ]; then printf %s "$s"; break; fi; done', "sh", Einstellungen.ordner + "/kitty", Einstellungen.ordner + "/terminal", wurzel.starterOrdner].concat(geprueft)
        stdout: StdioCollector {
            id: gefunden
        }
        onExited: {
            if (JSON.stringify(geprueft) !== JSON.stringify(wurzel.kandidaten)) {
                Qt.callLater(wurzel.pruefeShell);
                return;
            }
            const s = gefunden.text;
            vorgaben.art = s === wurzel.wunsch ? "" : s.endsWith("/zsh") ? "zsh" : s.endsWith("/bash") ? "bash" : "";
            vorgaben.shell = s;
            if (!wurzel._bereit) {
                const o = Einstellungen.ordner;
                reiterleiste.path = o + "/kitty/tab_bar.py";
                prompt.path = o + "/terminal/starship.toml";
                werte.path = o + "/terminal/werte";
                oeffnen.path = o + "/kitty/open-actions.conf";
                kitty.path = o + "/kitty/kitty.conf";
                wurzel._bereit = true;
                spaeter.restart();
                aufraeumen.restart();
            }
        }
    }
    Component.onCompleted: pruefeShell()
}
