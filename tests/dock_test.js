// Läuft hinter dock.js und ecken.js (siehe dock_test.sh). Meldet „gut" oder die erste Abweichung.
function los() {
    const j = JSON.stringify;
    const d = { x: 500, y: 700, width: 366, height: 60 };
    // Auslösezone: Vorgabe ganze Breite, Tiefe begrenzt.
    if (j(zone("unten", "breit", 10, 1366, 200, d)) !== '{"x":0,"y":190,"width":1366,"height":10}')
        return "Zone unten breit: " + j(zone("unten", "breit", 10, 1366, 200, d));
    if (j(zone("unten", "dock", 10, 1366, 200, d)) !== '{"x":476,"y":190,"width":414,"height":10}')
        return "Zone nur unter dem Dock: " + j(zone("unten", "dock", 10, 1366, 200, d));
    if (zone("unten", "breit", 999, 1366, 200, d).height !== 48 || zone("unten", "breit", "x", 1366, 200, d).height !== 8 || zone("unten", "breit", 0.4, 1366, 200, d).height !== 2)
        return "Zonentiefe nicht begrenzt";
    if (j(zone("rechts", "breit", 6, 300, 768, d)) !== '{"x":294,"y":0,"width":6,"height":768}')
        return "Zone rechts: " + j(zone("rechts", "breit", 6, 300, 768, d));
    if (zone("links", "breit", 6, 300, 768, d).x !== 0)
        return "Zone links nicht am Rand";
    // Hyprland-Befehle (Lua und alt), Adresse immer mit 0x.
    if (wegLegen(true, "55aa") !== 'hl.dsp.window.move({ window = "address:0x55aa", workspace = "special:minimiert", follow = false })')
        return "wegLegen lua: " + wegLegen(true, "55aa");
    if (wegLegen(false, "0x55aa") !== "movetoworkspacesilent special:minimiert,address:0x55aa")
        return "wegLegen alt: " + wegLegen(false, "0x55aa");
    if (zurueckHolen(true, "1", 3) !== 'hl.dsp.window.move({ window = "address:0x1", workspace = "3", follow = true })')
        return "zurueckHolen lua: " + zurueckHolen(true, "1", 3);
    if (zurueckHolen(false, "1", "x;rm") !== "movetoworkspace e+0,address:0x1")
        return "zurueckHolen nimmt fremde Arbeitsfläche an";
    if (fokus(true, "ab") !== 'hl.dsp.focus({ window = "address:0xab" })')
        return "fokus lua";
    // Autostart
    if (autostartDatei("firefox.desktop") !== "firefox.desktop" || autostartDatei("../x") !== "" || autostartDatei(".x") !== "" || autostartDatei("a b") !== "")
        return "autostartDatei prüft nicht";
    const a = autostart("Fire\nfox", "firefox %u\n[evil]", "firefox");
    if (a.split("\n").filter(z => z.startsWith("[")).length !== 1 || a.indexOf("Exec=firefox %u [evil]") < 0)
        return "autostart lässt Zeilenumbrüche durch: " + a;
    // Heiße Ecken
    if (gueltig("quatsch") !== "nichts" || gueltig("fenster") !== "fenster")
        return "gueltig";
    if (j(aktiv(true, { untenLinks: "fenster", untenRechts: "nichts", obenLinks: "sperren" }, false)) !== '[{"ecke":"untenLinks","aktion":"fenster"},{"ecke":"obenLinks","aktion":"sperren"}]')
        return "aktiv: " + j(aktiv(true, { untenLinks: "fenster", untenRechts: "nichts", obenLinks: "sperren" }, false));
    if (aktiv(true, { obenLinks: "sperren" }, true).length !== 0)
        return "oben links trotz Schnellzugriff";
    if (aktiv(false, { untenLinks: "fenster" }, false).length !== 0)
        return "aus, aber Ecken da";
    // Raster der Fensterübersicht
    let r = raster(0, 1000, 600);
    if (r.spalten !== 0)
        return "leeres Raster";
    r = raster(1, 1270, 520, 28);
    if (r.spalten !== 1 || r.breite > 520)
        return "ein Fenster: " + j(r);
    r = raster(6, 1270, 520, 28);
    if (r.spalten * r.zeilen < 6 || r.breite <= 0 || r.spalten > 6 || (r.zeilen * (r.hoehe + 34) + (r.zeilen - 1) * 28) > 520)
        return "sechs Fenster passen nicht: " + j(r);
    r = raster(20, 1270, 520, 28);
    if (r.spalten * r.zeilen < 20 || (r.zeilen * (r.hoehe + 34) + (r.zeilen - 1) * 28) > 520 + 1 || (r.spalten * r.breite + (r.spalten - 1) * 28) > 1270 + 1)
        return "zwanzig Fenster passen nicht: " + j(r);
    return "gut";
}
console.log(los());
