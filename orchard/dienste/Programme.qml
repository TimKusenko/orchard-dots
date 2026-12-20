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
        return !m || Einstellungen.wert(m[1] + ".an", m[1] === "assistent");
    }
    // Wie starte, merkt sich aber, was oft und was zuletzt benutzt wurde.
    function starteGezaehlt(e) {
        const g = Object.assign({}, Einstellungen.wert("suche.genutzt", {}));
        g[e.id] = (g[e.id] || 0) + 1;
        Einstellungen.setze("suche.genutzt", g);
        Einstellungen.setze("suche.zuletzt", [e.id].concat(Einstellungen.wert("suche.zuletzt", []).filter(x => x !== e.id)).slice(0, 8));
        starte(e);
    }
    // Fürs leere Suchfeld: Benutztes zuerst, dann was am Dock hängt, dann der Rest.
    function beliebteste(max) {
        const g = Einstellungen.wert("suche.genutzt", {}), z = Einstellungen.wert("suche.zuletzt", []), dock = Einstellungen.wert("dock.angeheftet", []);
        const p = e => Math.min(60, (g[e.id] || 0) * 4) + (z.indexOf(e.id) >= 0 ? 24 - 3 * z.indexOf(e.id) : 0) + (dock.indexOf(e.id) >= 0 ? 2 : 0);
        return alle.map((e, i) => [p(e), i, e]).sort((a, b) => b[0] - a[0] || a[1] - b[1]).slice(0, max).map(x => x[2]);
    }
    function angeheftet(e) {
        return Einstellungen.wert("dock.angeheftet", []).indexOf(e.id) >= 0;
    }
    function hefteUm(e) {
        const l = Einstellungen.wert("dock.angeheftet", []);
        Einstellungen.setze("dock.angeheftet", angeheftet(e) ? l.filter(x => x !== e.id) : l.concat([e.id]));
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
