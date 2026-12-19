// Orchard-Ergänzung zu Caelestia (GPL-3.0); dieses Repo: AGPL-3.0
// Tastenkürzel und Befehle für die Orchard-Module. Beim Anmelden startet es außerdem
// Serpantinum, wenn das zuletzt mit orchard-shell gewählt wurde.
//   hl.bind("SUPER + CTRL + W", hl.dsp.global("caelestia:orchardWallpapers"))
//   caelestia shell orchard wallpapers
import QtQuick
import Quickshell
import Quickshell.Io
import qs.components.misc
import qs.services
import qs.utils

Scope {
    // qmllint disable unresolved-type
    CustomShortcut {
        // qmllint enable unresolved-type
        name: "orchardWallpapers"
        description: "Orchard: wallpaper carousel"
        onPressed: OrchardConfig.carouselOpen = !OrchardConfig.carouselOpen
    }

    IpcHandler {
        function wallpapers(): void {
            OrchardConfig.carouselOpen = !OrchardConfig.carouselOpen;
        }

        function topbar(): void {
            OrchardConfig.set("topBar", "enabled", !OrchardConfig.topBar.enabled);
        }

        function dock(): void {
            OrchardConfig.set("dock", "enabled", !OrchardConfig.dock.enabled);
        }

        target: "orchard"
    }

    FileView {
        path: `${Quickshell.env("XDG_STATE_HOME") || `${Paths.home}/.local/state`}/orchard/shell`
        printErrors: false
        onLoaded: {
            if (text().trim() === "serpantinum")
                Quickshell.execDetached([`${Paths.home}/.local/bin/orchard-shell`, "boot"]);
        }
    }
}
