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
        command: ["sh", "-c", 'mkdir -p -m 700 "$1" "$2"; shift 2; for s; do if [ -f "$s" ] && [ -x "$s" ]; then printf %s "$s"; break; fi; done', "sh", Einstellungen.ordner + "/kitty", Einstellungen.ordner + "/terminal"].concat(geprueft)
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
            }
        }
    }
    Component.onCompleted: pruefeShell()
}
