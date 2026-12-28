pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../module/leiste/belegt.js" as Belegt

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
            ["anim_fenster", Bewegung.fenster],
            ["anim_fenster_art", JSON.stringify(Bewegung.fensterArt)],
            ["anim_flaechen", Bewegung.arbeitsflaechen],
            ["anim_flaechen_art", JSON.stringify(Bewegung.flaechenArt)],
            ["skalierung", JSON.stringify(/^(auto|[0-9.]+)$/.test(f("skalierung", "auto")) ? f("skalierung", "auto") : "auto")],
            ["abstand_aussen", Math.round(f("abstand", 10))],
            ["abstand_innen", Math.round(f("abstand", 10) / 2)],
            ["schatten", f("schatten", false) === true],
            // Stärke 0–100: weiter und dunkler. 50 entspricht dem bisherigen Schatten.
            ["schatten_weite", Math.round(6 + 0.16 * wurzel.schatten)],
            ["schatten_farbe", '"rgba(000000' + h(Math.min(0.75, 0.12 + 0.0042 * wurzel.schatten)) + ')"'],
            ["natuerlich_scrollen", f("natuerlichScrollen", true) === true],
            ["knoepfe_fremd", f("knoepfeFremd", true) === true],
            ["knoepfe_seite", f("knoepfeSeite", "links") === "rechts" ? '"rechts"' : '"links"'],
            ["knoepfe_leiste", '"rgba(' + h(Optik.grund.r) + h(Optik.grund.g) + h(Optik.grund.b) + 'f0)"'],
            ["knoepfe_text", '"rgba(' + h(Optik.text.r) + h(Optik.text.g) + h(Optik.text.b) + 'cc)"'],
            ["knoepfe_schrift", JSON.stringify(Optik.schrift)],
            // Xwayland für alte X11-Programme; aus spart einen Dauerprozess (Einstellungen → System → Leistung).
            ["xwayland", Einstellungen.wert("leistung.xwayland", true) !== false],
            ...wurzel.eingabe,
            ["rand_aktiv", '"rgba(' + h(a.r) + h(a.g) + h(a.b) + 'aa)"']
        ].map(p => "    " + p[0] + " = " + p[1] + ",").join("\n") + "\n}\n";
    }
    readonly property real schatten: Math.max(0, Math.min(100, Number(Einstellungen.wert("optik.schatten", 50)) || 0))
    // Einstellungen → Bildschirm, Tastatur, Maus: nur geprüfte Werte landen in der Lua-Datei.
    readonly property var eingabe: {
        const e = (k, v) => Einstellungen.wert(k, v);
        const zahl = (v, a, b, n) => typeof v === "number" && isFinite(v) ? Math.max(a, Math.min(b, v)) : n;
        const l = [];
        const modi = e("bildschirm.modi", {});
        const m = Object.keys(modi ?? {}).filter(k => /^[A-Za-z0-9-]+$/.test(k) && /^[0-9]+x[0-9]+@[0-9.]+$/.test(modi[k])).map(k => '["' + k + '"] = "' + modi[k] + '"');
        l.push(["modi", "{ " + m.join(", ") + " }"]);
        const b = (e("tastatur.belegungen", []) ?? []).filter(x => x && /^[a-z]{2,8}$/.test(x.belegung) && /^[A-Za-z0-9_-]*$/.test(x.variante ?? "")).slice(0, 4);
        if (b.length > 0) {
            l.push(["tastatur", JSON.stringify(b.map(x => x.belegung).join(","))]);
            l.push(["tastatur_variante", JSON.stringify(b.map(x => x.variante ?? "").join(","))]);
            l.push(["tastatur_optionen", JSON.stringify(b.length > 1 ? "grp:alt_shift_toggle" : "")]);
        }
        l.push(["wiederholung_verzoegerung", Math.round(zahl(e("tastatur.verzoegerung", 280), 150, 1000, 280))]);
        l.push(["wiederholung_rate", Math.round(zahl(e("tastatur.rate", 32), 10, 80, 32))]);
        l.push(["maus_tempo", (zahl(e("maus.tempo", 0), -100, 100, 0) / 100).toFixed(2)]);
        l.push(["maus_profil", e("maus.beschleunigung", true) === false ? '"flat"' : '"adaptive"']);
        l.push(["maus_natuerlich", e("maus.natuerlichScrollen", false) === true]);
        l.push(["linkshaender", e("maus.linkshaender", false) === true]);
        l.push(["tippen_klicken", e("touchpad.tippen", true) !== false]);
        l.push(["tipp_sperre", e("touchpad.tippSperre", true) !== false]);
        l.push(["touchpad_scroll", (zahl(e("touchpad.scrollTempo", 100), 20, 300, 100) / 100).toFixed(2)]);
        return l;
    }
    readonly property string tasten: {
        const e = Tasten.eigene;
        const z = Object.keys(e).filter(k => /^[a-z-]+$/.test(k) && typeof e[k] === "string" && /^[A-Za-z0-9_:+ ]*$/.test(e[k])).map(k => '    ["' + k + '"] = "' + e[k] + '",');
        return "-- Von Orchard erzeugt (Einstellungen → Tasten).\nreturn {\n" + z.join("\n") + "\n}\n";
    }
    onWerteChanged: verzug.restart()

    // Fensterknöpfe fremder Programme: beim Einschalten das Zusatzmodul gleich laden (beim Start lädt es hyprland.lua).
    readonly property bool knoepfeFremd: Einstellungen.wert("fenster.knoepfeFremd", true) === true
    onKnoepfeFremdChanged: if (knoepfeFremd && Einstellungen.bereit)
        Quickshell.execDetached(["orchard-fenster", "laden"])

    // Welche Fenster stoßen an die Leiste? Hyprland meldet Änderungen als Ereignis; erst dann wird nachgefragt
    // (kurz gesammelt), nie im Takt. belegt() ist eine Bindung: die Leiste blendet sich danach aus und ein.
    // Die Bildschirme fragt Orchard selbst ab (hyprctl -j monitors): Quickshell 0.3 liefert unter Hyprland 0.57
    // mit Lua-Konfiguration leere Monitore (Breite 0, keine aktive Arbeitsfläche) – damit blendete sich nie etwas aus.
    property int fensterStand: 0
    property bool _modulGefragt: false
    property bool _neuGeladen: false
    property var monitore: ({}) // Name → Eintrag aus hyprctl -j monitors
    readonly property bool mitHyprland: (Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ?? "") !== ""
    // Hat Hyprland schon geantwortet? Ohne Antwort (etwa unter sway) weiß Orchard nichts über die Fenster.
    readonly property bool fensterBekannt: Object.keys(monitore).length > 0
    function belegt(bildschirm, rand, reserve) {
        fensterStand;
        const m = Hyprland.monitors.values.find(x => x.name === bildschirm);
        const b = Belegt.bildschirm(monitore[bildschirm]) ?? Belegt.bildschirm(m ? Object.assign({}, m.lastIpcObject ?? {}, {
            x: m.x,
            y: m.y,
            width: m.width,
            height: m.height,
            scale: m.scale,
            activeWorkspace: { id: m.activeWorkspace?.id ?? 0 }
        }) : null);
        return b !== null && Belegt.belegt(Hyprland.toplevels.values.map(t => t.lastIpcObject), b, rand, reserve);
    }
    // Bildschirm mit dem Fokus, aktive Arbeitsfläche, Vollbild: Quickshell 0.3 liefert das unter Hyprland 0.57 nicht
    // mehr (focusedMonitor und monitorFor(…).activeWorkspace bleiben leer). Deshalb aus der eigenen Abfrage oben, mit
    // Quickshell als Rückfall (ältere Hyprland-Versionen) und – ohne jede Angabe, etwa unter sway – dem ersten Bildschirm.
    readonly property string fokusSchirm: Belegt.fokus(monitore) || (Hyprland.focusedMonitor?.name ?? "") || (Quickshell.screens.length === 1 ? Quickshell.screens[0].name : "")
    function arbeitsflaeche(bildschirm) {
        const j = monitore[bildschirm];
        if (j && typeof j.activeWorkspace?.id === "number" && j.activeWorkspace.id !== 0)
            return j.activeWorkspace.id;
        return Hyprland.monitors.values.find(x => x.name === bildschirm)?.activeWorkspace?.id ?? 0;
    }
    function vollbild(bildschirm) {
        fensterStand;
        const b = Belegt.bildschirm(monitore[bildschirm]);
        if (b === null)
            return Hyprland.monitors.values.find(x => x.name === bildschirm)?.activeWorkspace?.hasFullscreen ?? false;
        return Belegt.vollbild(Hyprland.toplevels.values.map(t => t.lastIpcObject), b);
    }
    readonly property int fokusFlaeche: arbeitsflaeche(fokusSchirm)
    // Fenster einer Arbeitsfläche und welche Flächen überhaupt Fenster haben (Quickshells Arbeitsflächen-Liste ist
    // unter 0.57 ebenfalls leer): aus den Fensterangaben, Rückfall auf Quickshells Zuordnung.
    function flaecheVon(t) {
        const id = t?.lastIpcObject?.workspace?.id;
        return typeof id === "number" ? id : (t?.workspace?.id ?? 0);
    }
    function fensterAuf(id) {
        fensterStand;
        return Hyprland.toplevels.values.filter(t => flaecheVon(t) === id);
    }
    readonly property var flaechenMitFenstern: {
        fensterStand;
        const l = [];
        for (const t of Hyprland.toplevels.values) {
            const id = flaecheVon(t);
            if (id > 0 && l.indexOf(id) < 0)
                l.push(id);
        }
        return l;
    }
    // Ist das Zusatzmodul hyprbars geladen? Dann zeichnet Hyprland die Knöpfe fremder Fenster selbst, und die
    // Leiste lässt ihre eigenen weg (keine doppelten). Gefragt wird beim Start und nach jedem Neuladen.
    property bool leistenDa: false
    Process {
        id: modulAbfrage
        command: ["hyprctl", "plugin", "list"]
        stdout: StdioCollector {
            onStreamFinished: wurzel.leistenDa = /hyprbars/i.test(text)
        }
    }
    Process {
        id: monitorAbfrage
        command: ["hyprctl", "-j", "monitors"]
        stdout: StdioCollector {
            onStreamFinished: {
                const neu = {};
                try {
                    for (const x of JSON.parse(text))
                        if (x && typeof x.name === "string")
                            neu[x.name] = x;
                } catch (e) {
                    return;
                }
                wurzel.monitore = neu;
            }
        }
    }
    readonly property var _ereignisse: ["configreloaded", "openwindow", "closewindow", "movewindow", "movewindowv2", "changefloatingmode", "fullscreen", "workspace", "workspacev2", "activespecial", "activespecialv2", "focusedmon", "focusedmonv2", "monitoradded", "monitoraddedv2", "monitorremoved", "activewindowv2"]
    Connections {
        target: Hyprland
        function onRawEvent(e) {
            if (e.name === "configreloaded")
                wurzel._neuGeladen = true;
            if (wurzel._ereignisse.indexOf(e.name) >= 0)
                nachfragen.restart();
        }
    }
    Timer {
        id: nachfragen
        interval: 90
        running: true
        onTriggered: {
            // Ohne Hyprland (etwa in der Test-VM unter sway) gibt es nichts zu fragen.
            if (!wurzel.mitHyprland)
                return;
            Hyprland.refreshToplevels();
            Hyprland.refreshMonitors();
            if (!monitorAbfrage.running)
                monitorAbfrage.running = true;
            if (!wurzel._modulGefragt || wurzel._neuGeladen) {
                wurzel._modulGefragt = true;
                wurzel._neuGeladen = false;
                if (!modulAbfrage.running)
                    modulAbfrage.running = true;
            }
            gemeldet.restart();
        }
    }
    // Die Antworten kommen gleich danach: dann noch einmal rechnen.
    Timer {
        id: gemeldet
        interval: 160
        onTriggered: wurzel.fensterStand++
    }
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
