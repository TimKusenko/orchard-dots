.pragma library
// Rechnungen fürs Dock ohne Qt, damit tests/dock_test.sh sie prüfen kann.

// Auslösezone beim automatischen Ausblenden, in Koordinaten des Dock-Fensters.
// lage: unten/links/rechts; art: "dock" (nur unter dem Dock) oder "breit" (ganze Kante);
// tiefe: wie weit die Zone von der Kante hineinreicht (px); b/h: Fenstergröße; d: Dock-Fläche {x, y, width, height}.
function zone(lage, art, tiefe, b, h, d) {
    const t = Math.max(2, Math.min(48, Math.round(Number(tiefe) || 8)));
    const breit = art !== "dock";
    if (lage === "links" || lage === "rechts") {
        const y = breit ? 0 : Math.max(0, d.y - 24), hh = breit ? h : Math.min(h - y, d.height + 48);
        return { x: lage === "links" ? 0 : b - t, y: y, width: t, height: hh };
    }
    const x = breit ? 0 : Math.max(0, d.x - 24), w = breit ? b : Math.min(b - x, d.width + 48);
    return { x: x, y: h - t, width: w, height: t };
}

// Hyprland-Befehle für Fenster. lua: Hyprland mit Lua-Konfiguration (ab 0.55).
function adresse(a) {
    const s = String(a ?? "");
    return s.startsWith("0x") ? s : "0x" + s;
}
function wegLegen(lua, a) {
    const w = "address:" + adresse(a);
    return lua ? 'hl.dsp.window.move({ window = "' + w + '", workspace = "special:minimiert", follow = false })' : "movetoworkspacesilent special:minimiert," + w;
}
function zurueckHolen(lua, a, arbeitsflaeche) {
    const w = "address:" + adresse(a), ziel = /^-?[0-9]+$/.test(String(arbeitsflaeche)) ? String(arbeitsflaeche) : "e+0";
    return lua ? 'hl.dsp.window.move({ window = "' + w + '", workspace = "' + ziel + '", follow = true })' : "movetoworkspace " + ziel + "," + w;
}
function fokus(lua, a) {
    const w = "address:" + adresse(a);
    return lua ? 'hl.dsp.focus({ window = "' + w + '" })' : "focuswindow " + w;
}

// Minimal-Eintrag für „Bei der Anmeldung öffnen" (~/.config/autostart). Zeilenumbrüche fliegen raus.
function autostart(name, befehl, symbol) {
    const rein = s => String(s ?? "").replace(/[\r\n]+/g, " ").trim();
    return "[Desktop Entry]\nType=Application\nName=" + rein(name) + "\nExec=" + rein(befehl) + (rein(symbol) ? "\nIcon=" + rein(symbol) : "") + "\nX-Orchard=dock\n";
}
// Nur harmlose Dateinamen für die Autostart-Datei.
function autostartDatei(id) {
    const s = String(id ?? "").replace(/\.desktop$/, "");
    return /^[A-Za-z0-9._-]+$/.test(s) && !s.startsWith(".") ? s + ".desktop" : "";
}
