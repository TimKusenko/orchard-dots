// Orchard-Ergänzung zu Caelestia (GPL-3.0); dieses Repo: AGPL-3.0
// Liest und schreibt ~/.config/caelestia/orchard.json (eigene Orchard-Einstellungen,
// weil Caelestias shell.json-Schema im C++-Plugin steckt). Fehlende oder kaputte
// Datei und fehlende Schlüssel ergeben immer die Standardwerte.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Caelestia.I18n
import qs.utils

Singleton {
    id: root

    readonly property DesktopIconsConfig desktopIcons: DesktopIconsConfig {}
    readonly property TopBarConfig topBar: TopBarConfig {}
    readonly property DockConfig dock: DockConfig {}
    readonly property WallpaperConfig wallpaper: WallpaperConfig {}

    // Reihenfolge = Nummern in assets/shaders/orchard-transition.frag
    readonly property list<string> transitions: ["fade", "split", "circle", "wipe", "paint", "wave", "blinds", "clock", "hexagon", "ink"]

    // shell.qml setzt beides, sobald das Modul wirklich geladen ist. So bleibt bei einem
    // Fehler darin kein leerer Streifen frei.
    property bool topBarReady: false
    property bool dockReady: false
    readonly property int topBarSpace: topBar.enabled && topBarReady ? topBar.height : 0
    readonly property int dockSpace: dock.enabled && dockReady && !dock.autoHide ? dock.iconSize + dockPadding * 2 + dockMargin : 0
    readonly property int dockPadding: 8
    readonly property int dockMargin: 6

    property bool carouselOpen: false

    property var raw: ({})
    property bool broken: false

    function t(de: string, en: string): string {
        return Tr.locale.name.startsWith("de") ? de : en;
    }

    function expandHome(p: string): string {
        const home = Quickshell.env("HOME");
        if (p === "~")
            return home;
        if (p.startsWith("~/"))
            return home + p.slice(1);
        return p;
    }

    function part(data: var, name: string): var {
        const p = data ? data[name] : null;
        return p && typeof p === "object" && !Array.isArray(p) ? p : {};
    }

    function bool(v: var, fallback: bool): bool {
        return typeof v === "boolean" ? v : fallback;
    }

    function num(v: var, fallback: int, min: int, max: int): int {
        return typeof v === "number" && isFinite(v) ? Math.max(min, Math.min(max, Math.round(v))) : fallback;
    }

    function apply(data: var): void {
        const d = part(data, "desktopIcons");
        desktopIcons.enabled = bool(d.enabled, true);
        desktopIcons.path = expandHome(typeof d.path === "string" && d.path.length > 0 ? d.path : "~/Desktop");
        desktopIcons.iconSize = num(d.iconSize, 56, 16, 256);
        desktopIcons.showHidden = bool(d.showHidden, false);

        const b = part(data, "topBar");
        topBar.enabled = bool(b.enabled, true);
        topBar.height = num(b.height, 30, 24, 60);
        topBar.showTitle = bool(b.showTitle, true);
        topBar.showWorkspaces = bool(b.showWorkspaces, true);
        topBar.showTray = bool(b.showTray, true);
        topBar.showSeconds = bool(b.showSeconds, false);

        const k = part(data, "dock");
        dock.enabled = bool(k.enabled, true);
        dock.iconSize = num(k.iconSize, 44, 24, 96);
        dock.magnification = bool(k.magnification, true);
        dock.autoHide = bool(k.autoHide, false);
        dock.showRunning = bool(k.showRunning, true);
        dock.pinned = Array.isArray(k.pinned) ? k.pinned.filter(i => typeof i === "string" && i.length > 0) : dock.defaultPinned;

        const w = part(data, "wallpaper");
        wallpaper.transition = ["caelestia", "random", ...transitions].includes(w.transition) ? w.transition : "circle";
        wallpaper.duration = num(w.duration, 900, 200, 4000);
    }

    // Ändert genau einen Wert und lässt alles andere in der Datei stehen, auch
    // Schlüssel, die Orchard nicht kennt.
    function set(section: string, key: string, value: var): void {
        if (broken) {
            console.warn("orchard.json ist kein gültiges JSON und wird deshalb nicht überschrieben.");
            return;
        }
        const next = JSON.parse(JSON.stringify(raw));
        next[section] = Object.assign({}, part(next, section), {
            [key]: value
        });
        raw = next;
        apply(next);
        file.setText(JSON.stringify(next, null, 2) + "\n");
    }

    function setPinned(id: string, pinned: bool): void {
        const rest = dock.pinned.filter(i => i !== id);
        set("dock", "pinned", pinned ? [...rest, id] : rest);
    }

    FileView {
        id: file

        path: `${Paths.config}/orchard.json`
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                const data = JSON.parse(text());
                root.raw = data && typeof data === "object" && !Array.isArray(data) ? data : {};
                root.broken = false;
                root.apply(root.raw);
            } catch (e) {
                console.warn(`orchard.json ist kein gültiges JSON, nutze Standardwerte: ${e}`);
                root.broken = true;
                root.apply({});
            }
        }
        onLoadFailed: {
            root.raw = {};
            root.broken = false;
            root.apply({});
        }
    }

    component DesktopIconsConfig: QtObject {
        property bool enabled: true
        property string path: `${Quickshell.env("HOME")}/Desktop`
        property int iconSize: 56
        property bool showHidden: false
    }

    component TopBarConfig: QtObject {
        property bool enabled: true
        property int height: 30
        property bool showTitle: true
        property bool showWorkspaces: true
        property bool showTray: true
        property bool showSeconds: false
    }

    component DockConfig: QtObject {
        readonly property list<string> defaultPinned: ["thunar", "firefox", "google-chrome", "chromium", "foot"]
        property bool enabled: true
        property int iconSize: 44
        property bool magnification: true
        property bool autoHide: false
        property bool showRunning: true
        property list<string> pinned: defaultPinned
    }

    component WallpaperConfig: QtObject {
        property string transition: "circle"
        property int duration: 900
    }
}
