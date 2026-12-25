.pragma library
// Menüs für die Menüleiste oben. Ein Menü: { id, de, en, punkte: [ Punkt | { strich: true } ] },
// ein Punkt: { id, de, en, taste?, aus? (ausgegraut), haken? }. Die Kennung sagt, wer ihn ausführt:
//   fenster.<tat>     orchard-fenster <tat> (die Leiste selbst, auch für fremde Programme)
//   hilfe.tasten      Einstellungen → Tasten (die Leiste selbst)
//   app.einstellungen Einstellungen → Seite des Programms (die Leiste selbst)
//   alles andere      geht an das Programm (qs ipc call fenster menue <id>)
// Ohne QML-Abhängigkeiten, damit tests/fenster_test.js es prüfen kann.
const S = { strich: true };

function fensterPunkte() {
    return [
        { id: "fenster.ausblenden", de: "Ausblenden", en: "Minimise", taste: "Super+H" },
        { id: "fenster.maximieren", de: "Maximieren", en: "Zoom" },
        { id: "fenster.vollbild", de: "Vollbild", en: "Enter Full Screen", taste: "Super+F" },
        S,
        { id: "fenster.links", de: "Nach links", en: "Move Left", taste: "Super+Umschalt+←" },
        { id: "fenster.rechts", de: "Nach rechts", en: "Move Right", taste: "Super+Umschalt+→" },
        { id: "fenster.schweben", de: "Schweben lassen", en: "Float", taste: "Super+V" },
        S,
        { id: "fenster.ausgeblendete", de: "Ausgeblendete Fenster zeigen", en: "Show Minimised Windows" },
        S,
        { id: "fenster.schliessen", de: "Schließen", en: "Close", taste: "Super+Q" }
    ];
}

function hilfePunkte() {
    return [{ id: "hilfe.tasten", de: "Tastenkürzel", en: "Keyboard Shortcuts" }];
}

// Für fremde Programme: Programmname, Fenster und Hilfe.
function allgemein(name) {
    return [
        { id: "app", de: name, en: name, fett: true, punkte: [
            { id: "fenster.ausblenden", de: name + " ausblenden", en: "Hide " + name, taste: "Super+H" },
            S,
            { id: "fenster.schliessen", de: name + " schließen", en: "Close " + name, taste: "Super+Q" }] },
        { id: "fenster", de: "Fenster", en: "Window", punkte: fensterPunkte() },
        { id: "hilfe", de: "Hilfe", en: "Help", punkte: hilfePunkte() }
    ];
}

// Für Orchard-Programme: die gewohnten Menüs, darin zuerst die Punkte des Programms.
// eigene: [{ id: "ablage"|"bearbeiten"|"darstellung"|"fenster"|"hilfe"|<neu>, de?, en?, punkte: […] }]
function orchard(name, eigene, mitEinstellungen) {
    const von = id => (eigene || []).filter(m => m && m.id === id).reduce((l, m) => l.concat(m.punkte || []), []);
    const mit = (l, rest) => l.length > 0 && rest.length > 0 ? l.concat([S], rest) : l.concat(rest);
    const menues = [
        { id: "app", de: name, en: name, fett: true, punkte: [].concat(
            mitEinstellungen ? [{ id: "app.einstellungen", de: "Einstellungen …", en: "Settings …", taste: "Strg+," }, S] : [],
            [{ id: "fenster.ausblenden", de: name + " ausblenden", en: "Hide " + name, taste: "Super+H" }, S,
             { id: "app.beenden", de: name + " beenden", en: "Quit " + name, taste: "Strg+Q" }]) },
        { id: "ablage", de: "Ablage", en: "File", punkte: mit(von("ablage"), [{ id: "fenster.schliessen", de: "Fenster schließen", en: "Close Window", taste: "Super+Q" }]) },
        { id: "bearbeiten", de: "Bearbeiten", en: "Edit", punkte: mit([
            { id: "bearbeiten.undo", de: "Widerrufen", en: "Undo", taste: "Strg+Z" },
            { id: "bearbeiten.redo", de: "Wiederholen", en: "Redo", taste: "Strg+Umschalt+Z" },
            S,
            { id: "bearbeiten.cut", de: "Ausschneiden", en: "Cut", taste: "Strg+X" },
            { id: "bearbeiten.copy", de: "Kopieren", en: "Copy", taste: "Strg+C" },
            { id: "bearbeiten.paste", de: "Einfügen", en: "Paste", taste: "Strg+V" },
            { id: "bearbeiten.selectAll", de: "Alles auswählen", en: "Select All", taste: "Strg+A" }], von("bearbeiten")) },
        { id: "darstellung", de: "Darstellung", en: "View", punkte: mit(von("darstellung"), [{ id: "fenster.vollbild", de: "Vollbild", en: "Enter Full Screen", taste: "Super+F" }]) }
    ];
    // Eigene Menüs des Programms (z. B. „Gehe zu“) stehen vor Fenster und Hilfe.
    for (const m of eigene || [])
        if (m && ["app", "ablage", "bearbeiten", "darstellung", "fenster", "hilfe"].indexOf(m.id) < 0 && (m.punkte || []).length > 0)
            menues.push({ id: m.id, de: m.de || m.id, en: m.en || m.de || m.id, punkte: m.punkte });
    menues.push({ id: "fenster", de: "Fenster", en: "Window", punkte: mit(von("fenster"), fensterPunkte()) });
    menues.push({ id: "hilfe", de: "Hilfe", en: "Help", punkte: mit(von("hilfe"), hilfePunkte()) });
    return menues;
}

// Nur Punkte mit gültiger Kennung; unbekannte Felder fallen weg (die Datei liest die Leiste).
function sauber(menues) {
    const gut = s => typeof s === "string" && /^[a-zA-Z0-9._:-]{1,64}$/.test(s);
    const text = s => typeof s === "string" ? s.slice(0, 80) : "";
    return (Array.isArray(menues) ? menues : []).filter(m => m && gut(m.id)).slice(0, 12).map(m => ({
        id: m.id, de: text(m.de), en: text(m.en || m.de), fett: m.fett === true,
        punkte: (Array.isArray(m.punkte) ? m.punkte : []).filter(p => p && (p.strich === true || gut(p.id))).slice(0, 40).map(p => p.strich === true ? { strich: true } : {
            id: p.id, de: text(p.de), en: text(p.en || p.de), taste: text(p.taste), aus: p.aus === true, haken: p.haken === true
        })
    }));
}

// Wer führt aus? "leiste" (orchard-fenster, Einstellungen) oder "app" (an das Programm schicken).
function wer(id) {
    return /^(fenster\.|hilfe\.tasten$|app\.einstellungen$)/.test(id) ? "leiste" : "app";
}
