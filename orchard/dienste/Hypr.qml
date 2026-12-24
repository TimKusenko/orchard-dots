pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Schreibt die Werte, die Hyprland selbst braucht, nach ~/.config/orchard/*.lua und lädt Hyprland
// nur neu, wenn sich wirklich etwas geändert hat.
Singleton {
    id: wurzel

    readonly property string werte: {
        const h = v => Math.round(v * 255).toString(16).padStart(2, "0");
        const a = Optik.akzent;
        const f = (k, v) => Einstellungen.wert("fenster." + k, v);
        return "-- Von Orchard erzeugt. Eigenes gehört in eigene.lua.\nreturn {\n" + [
            ["rundung", Math.max(0, Optik.rundung - 6)],
            ["blur", Optik.stufe === "weich" || Optik.stufe === "glasplus"],
            ["flaechen_blur", Optik.stufe === "weich" || Optik.stufe === "glasplus"],
            ["blur_groesse", 3 + Math.round(Math.max(0, Math.min(100, Einstellungen.wert("optik.unschaerfe", 55))) / 12)],
            ["animationen", Bewegung.an],
            ["tempo", Math.max(0.25, Bewegung.tempo)],
            ["stil", JSON.stringify(Bewegung.stil)],
            ["skalierung", JSON.stringify(/^(auto|[0-9.]+)$/.test(f("skalierung", "auto")) ? f("skalierung", "auto") : "auto")],
            ["abstand_aussen", Math.round(f("abstand", 10))],
            ["abstand_innen", Math.round(f("abstand", 10) / 2)],
            ["schatten", f("schatten", false) === true],
            ["natuerlich_scrollen", f("natuerlichScrollen", true) === true],
            ["rand_aktiv", '"rgba(' + h(a.r) + h(a.g) + h(a.b) + 'aa)"']
        ].map(p => "    " + p[0] + " = " + p[1] + ",").join("\n") + "\n}\n";
    }
    readonly property string tasten: {
        const e = Tasten.eigene;
        const z = Object.keys(e).filter(k => /^[a-z-]+$/.test(k) && typeof e[k] === "string" && /^[A-Za-z0-9_:+ ]*$/.test(e[k])).map(k => '    ["' + k + '"] = "' + e[k] + '",');
        return "-- Von Orchard erzeugt (Einstellungen → Tasten).\nreturn {\n" + z.join("\n") + "\n}\n";
    }
    onWerteChanged: verzug.restart()
    onTastenChanged: verzug.restart()

    // Andere Programme (GTK, Browser, Qt über das Portal) folgen hell und dunkel.
    readonly property bool dunkel: Optik.dunkel
    onDunkelChanged: programme.restart()
    // Symbol-Thema (Einstellungen → Symbole): orchard-symbole setzt es für GTK, Qt und KDE.
    readonly property string symbolThema: Einstellungen.wert("optik.symbolThema", "automatisch")
    onSymbolThemaChanged: programme.restart()
    Timer {
        id: programme
        interval: 400
        running: true
        onTriggered: {
            const d = wurzel.dunkel;
            for (const [k, w] of [["color-scheme", d ? "prefer-dark" : "prefer-light"], ["gtk-theme", d ? "adw-gtk3-dark" : "adw-gtk3"]])
                Quickshell.execDetached(["gsettings", "set", "org.gnome.desktop.interface", k, w]);
            Quickshell.execDetached(["orchard-symbole", "setze", wurzel.symbolThema, d ? "dunkel" : "hell"]);
        }
    }

    Timer {
        id: verzug
        interval: 500
        running: true
        onTriggered: {
            let neu = false;
            for (const [d, t] of [[werteDatei, wurzel.werte], [tastenDatei, wurzel.tasten]]) {
                if (d.text() === t)
                    continue;
                d.setText(t);
                neu = true;
            }
            if (neu)
                Quickshell.execDetached(["hyprctl", "reload"]);
        }
    }
    component Datei: FileView {
        blockLoading: true
        blockWrites: true
        atomicWrites: true
        printErrors: false
    }
    Datei {
        id: werteDatei
        path: Einstellungen.ordner + "/hypr-werte.lua"
    }
    Datei {
        id: tastenDatei
        path: Einstellungen.ordner + "/tasten.lua"
    }
}
