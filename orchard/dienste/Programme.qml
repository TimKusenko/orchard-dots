pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Wayland

Singleton {
    id: wurzel

    readonly property var alle: DesktopEntries.applications.values.filter(p => !p.noDisplay).sort((a, b) => a.name.localeCompare(b.name))
    readonly property var fenster: ToplevelManager.toplevels.values

    function eintrag(id) {
        return DesktopEntries.byId(id) ?? DesktopEntries.heuristicLookup(id) ?? null;
    }
    function symbol(e, ersatz) {
        return Quickshell.iconPath(e?.icon || ersatz || "application-x-executable", "application-x-executable");
    }
    function fensterVon(e) {
        if (!e)
            return [];
        return fenster.filter(f => eintrag(f.appId) === e);
    }
    function starte(e) {
        if (!e)
            return;
        if (e.runInTerminal)
            Quickshell.execDetached({
                command: ["kitty", "-e"].concat(e.command),
                workingDirectory: e.workingDirectory || Quickshell.env("HOME")
            });
        else
            e.execute();
    }
}
