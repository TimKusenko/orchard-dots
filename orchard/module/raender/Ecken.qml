import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import qs.dienste
import "ecken.js" as EckenJs
import "../dock/dock.js" as DockJs

// Heiße Ecken (unten links, unten rechts, wahlweise oben links) und was sie tun.
// Einstellungen: ecken.an, ecken.untenLinks, ecken.untenRechts, ecken.obenLinks, ecken.verzoegerung, ecken.leuchten.
// Tasten/Skripte: qs -c orchard ipc call ecken tue fenster
Scope {
    id: wurzel

    readonly property var liste: EckenJs.aktiv(Einstellungen.wert("ecken.an", true), {
        untenLinks: Einstellungen.wert("ecken.untenLinks", "fenster"),
        untenRechts: Einstellungen.wert("ecken.untenRechts", "schreibtisch"),
        obenLinks: Einstellungen.wert("ecken.obenLinks", "nichts")
    }, Einstellungen.wert("raender.ecke", true) && Einstellungen.wert("schnellzugriff.seite", "rechts") === "links")

    function tue(aktion, schirm) {
        switch (EckenJs.gueltig(aktion)) {
        case "fenster":
            schalteFenster(schirm);
            break;
        case "schreibtisch":
            schalteSchreibtisch();
            break;
        case "sperren":
            Quickshell.execDetached(["qs", "-c", "orchard", "ipc", "call", "sperre", "sperren"]);
            break;
        case "mitteilungen":
        case "assistent":
        case "uebersicht":
        case "programme":
        case "schnellzugriff":
            Flaechen.umschalten(aktion);
            break;
        }
    }

    // Übersicht aller Fenster
    property string fensterSchirm: ""
    function schalteFenster(schirm) {
        if (fensterSchirm !== "") {
            wahl.item?.zu();
            return;
        }
        Flaechen.schliesse();
        fensterSchirm = schirm || Hyprland.focusedMonitor?.name || (Quickshell.screens[0]?.name ?? "");
    }
    LazyLoader {
        id: wahl
        active: wurzel.fensterSchirm !== ""
        Fensterwahl {
            schirm: Quickshell.screens.find(s => s.name === wurzel.fensterSchirm) ?? Quickshell.screens[0]
            onFertig: wurzel.fensterSchirm = ""
            onGeholt: t => {
                wurzel.hole(t);
                zu();
            }
        }
    }
    function hyprVon(f) {
        return (Hyprland.toplevels?.values ?? []).find(t => t.wayland === f) ?? null;
    }
    function hole(f) {
        const h = hyprVon(f), ws = h?.workspace?.name ?? "";
        if (h && ws.startsWith("special:")) {
            Hyprland.dispatch(DockJs.zurueckHolen(Hyprland.usingLua, h.address, Hyprland.focusedWorkspace?.id ?? ""));
            Hyprland.dispatch(DockJs.fokus(Hyprland.usingLua, h.address));
        } else
            f.activate();
    }

    // Schreibtisch zeigen: alle Fenster der aktuellen Arbeitsfläche zur Seite legen, nochmal: zurück.
    property var beiseite: [] // [{ adresse, arbeitsflaeche }]
    function schalteSchreibtisch() {
        const lua = Hyprland.usingLua;
        if (beiseite.length > 0) {
            for (const b of beiseite)
                Hyprland.dispatch(DockJs.zurueckHolen(lua, b.adresse, b.arbeitsflaeche));
            beiseite = [];
        } else {
            const ws = Hyprland.focusedWorkspace;
            if (!ws)
                return;
            const l = [];
            for (const t of Hyprland.toplevels?.values ?? [])
                if (t.workspace === ws) {
                    l.push({ adresse: t.address, arbeitsflaeche: ws.id });
                    Hyprland.dispatch(lua ? 'hl.dsp.window.move({ window = "address:' + DockJs.adresse(t.address) + '", workspace = "special:schreibtisch", follow = false })' : "movetoworkspacesilent special:schreibtisch,address:" + DockJs.adresse(t.address));
                }
            beiseite = l;
        }
        Qt.callLater(Hyprland.refreshToplevels);
    }

    Variants {
        model: {
            const l = [];
            for (const s of Quickshell.screens)
                for (const e of wurzel.liste)
                    l.push({ schirm: s, ecke: e.ecke, aktion: e.aktion });
            return l;
        }
        Ecke {
            onAusgeloest: (a, s) => wurzel.tue(a, s)
        }
    }

    IpcHandler {
        target: "ecken"
        function tue(aktion: string): void {
            wurzel.tue(aktion, "");
        }
    }
}
