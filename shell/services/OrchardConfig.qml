// Orchard-Ergänzung zu Caelestia (GPL-3.0); dieses Repo: AGPL-3.0
// Liest ~/.config/caelestia/orchard.json (eigene Orchard-Einstellungen, weil
// Caelestias shell.json-Schema im C++-Plugin steckt). Fehlende oder kaputte
// Datei und fehlende Schlüssel ergeben immer die Standardwerte.
pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.utils

Singleton {
    id: root

    readonly property DesktopIconsConfig desktopIcons: DesktopIconsConfig {}

    function expandHome(p: string): string {
        const home = Quickshell.env("HOME");
        if (p === "~")
            return home;
        if (p.startsWith("~/"))
            return home + p.slice(1);
        return p;
    }

    function apply(data: var): void {
        const raw = data?.desktopIcons;
        const d = raw && typeof raw === "object" ? raw : {};

        desktopIcons.enabled = typeof d.enabled === "boolean" ? d.enabled : true;
        desktopIcons.path = expandHome(typeof d.path === "string" && d.path.length > 0 ? d.path : "~/Desktop");
        desktopIcons.iconSize = typeof d.iconSize === "number" && isFinite(d.iconSize) ? Math.max(16, Math.min(256, Math.round(d.iconSize))) : 56;
        desktopIcons.showHidden = typeof d.showHidden === "boolean" ? d.showHidden : false;
    }

    FileView {
        path: `${Paths.config}/orchard.json`
        watchChanges: true
        printErrors: false
        onFileChanged: reload()
        onLoaded: {
            try {
                root.apply(JSON.parse(text()));
            } catch (e) {
                console.warn(`orchard.json ist kein gültiges JSON, nutze Standardwerte: ${e}`);
                root.apply({});
            }
        }
        onLoadFailed: root.apply({})
    }

    component DesktopIconsConfig: QtObject {
        property bool enabled: true
        property string path: `${Quickshell.env("HOME")}/Desktop`
        property int iconSize: 56
        property bool showHidden: false
    }
}
