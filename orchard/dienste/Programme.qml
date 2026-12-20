pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Wayland

Singleton {
    id: wurzel

    readonly property var alle: DesktopEntries.applications.values.filter(p => !p.noDisplay && _an(p.id)).sort((a, b) => a.name.localeCompare(b.name))
    readonly property var fenster: ToplevelManager.toplevels.values

    // Eigene Programme, die noch nicht eingeschaltet sind, stehen auch nicht in der Liste.
    function _an(id) {
        const m = /^orchard-(assistent|infrastruktur|geschaeft)$/.exec(id);
        return !m || Einstellungen.wert(m[1] + ".an", false);
    }
    // Wie starte, merkt sich aber, was oft benutzt wird.
    function starteGezaehlt(e) {
        const g = Object.assign({}, Einstellungen.wert("suche.genutzt", {}));
        g[e.id] = (g[e.id] || 0) + 1;
        Einstellungen.setze("suche.genutzt", g);
        starte(e);
    }
    function eintrag(id) {
        // Das einzige Fenster der Shell selbst sind die Einstellungen.
        if (id === "org.quickshell")
            id = "orchard-einstellungen";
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
