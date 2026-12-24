// Läuft hinter finden.js (siehe optik_test.sh). Meldet „gut" oder die erste Abweichung.
function los() {
    // Schriften: nach Familie gebündelt, Schnitte gezählt, feste Breite erkannt, Versteckte weg.
    const fc = "Inter\tBold\t\nInter\tRegular\t\nInter\tRegular\t\nAdwaita Mono\tBold\t100\nAdwaita Mono\tRegular\t100\n.Versteckt\tRegular\t\nJetBrainsMono Nerd Font\tRegular\t90\nadobe Garamond\t\t\n\n";
    const l = schriften(fc);
    if (JSON.stringify(l.map(s => s.name)) !== '["adobe Garamond","Adwaita Mono","Inter","JetBrainsMono Nerd Font"]')
        return "Reihenfolge/Bündelung: " + JSON.stringify(l.map(s => s.name));
    const inter = l.find(s => s.name === "Inter");
    if (inter.stile !== 2 || inter.fest)
        return "Inter: " + JSON.stringify(inter);
    if (!l.find(s => s.name === "Adwaita Mono").fest || !l.find(s => s.name === "JetBrainsMono Nerd Font").fest)
        return "feste Breite nicht erkannt";
    if (schriften("").length !== 0)
        return "leere Ausgabe ergibt Schriften";
    // Filter: nur feste Breite, Suche ohne Groß/klein, die gewählte bleibt sichtbar.
    if (JSON.stringify(filtere(l, "", true, "").map(s => s.name)) !== '["Adwaita Mono","JetBrainsMono Nerd Font"]')
        return "Filter feste Breite";
    if (JSON.stringify(filtere(l, "mono", true, "Inter").map(s => s.name)) !== '["Adwaita Mono","Inter","JetBrainsMono Nerd Font"]')
        return "gewählte Schrift fehlt im Filter";
    if (filtere(l, "GARA", false, "").length !== 1)
        return "Suche ohne Groß/klein";
    // Einstellungssuche: Titel, Hilfetext, Werte, Zwischenüberschrift; jedes Wort muss passen.
    const seiten = [
        { id: "aussehen", de: "Aussehen", en: "Appearance", symbol: "palette", punkte: [
            { w: "optik.modus", art: "wahl", de: "Modus", en: "Mode", werte: [["dunkel", "Dunkel", "Dark"], ["hell", "Hell", "Light"]] },
            { art: "gruppe", de: "Sprache", en: "Language" },
            { w: "sprache", art: "wahl", de: "Auswahl", en: "Choice", werte: [] }] },
        { id: "schrift", de: "Schrift", en: "Fonts", symbol: "text_fields", punkte: [
            { w: "optik.schriftGroesse", art: "regler", de: "Schriftgröße", en: "Font size" },
            { w: "terminal.schrift", art: "schrift", de: "Schriftart mit fester Breite", en: "Monospaced font", hde: "Für das Terminal.", hen: "For the terminal." }] },
        { id: "terminal", de: "Terminal", en: "Terminal", symbol: "terminal", punkte: [
            { w: "terminal.schriftGroesse", art: "regler", de: "Schriftgröße", en: "Font size" }] }
    ];
    let t = suche(seiten, "  ");
    if (t.length !== 0)
        return "leere Frage findet etwas";
    t = suche(seiten, "schrift");
    if (JSON.stringify(t.map(g => g.seite)) !== '["schrift","terminal"]' || t[0].punkte.length !== 2 || t[0].punkte[0].seite !== "schrift")
        return "Gruppierung nach Seite: " + JSON.stringify(t);
    if (suche(seiten, "grosse").length !== 2 || suche(seiten, "größe")[0].punkte[0].w !== "optik.schriftGroesse")
        return "Umlaute gleich behandelt";
    if (suche(seiten, "hell")[0]?.punkte[0].w !== "optik.modus")
        return "Auswahlwerte werden nicht durchsucht";
    if (suche(seiten, "language")[0]?.punkte[0].w !== "sprache")
        return "Zwischenüberschrift wird nicht durchsucht";
    if (suche(seiten, "terminal font").length !== 2 || suche(seiten, "terminal xyz").length !== 0)
        return "Wörter nicht einzeln geprüft";
    if (suche(seiten, "for the terminal")[0]?.punkte[0].w !== "terminal.schrift")
        return "englischer Hilfetext";
    // Titeltreffer stehen vor Hilfetexttreffern.
    t = suche(seiten, "terminal");
    if (t[0].seite !== "schrift" && t[0].seite !== "terminal")
        return "Terminal nicht gefunden";
    return "gut";
}
console.log(los());
