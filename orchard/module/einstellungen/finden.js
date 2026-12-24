.pragma library

// Reine Rechnungen für die Einstellungen (getestet in tests/optik_test.sh).

// Ausgabe von fc-list --format '%{family[0]}\t%{style[0]}\t%{spacing}\n' nach Familie bündeln.
// Ergebnis: [{ name, stile, fest }], fest = mindestens ein Schnitt mit fester Breite (100) oder doppelter (90).
function schriften(text) {
    const m = {};
    for (const zeile of String(text).split("\n")) {
        const t = zeile.split("\t");
        const name = (t[0] || "").trim();
        // Versteckte Familien (mit Punkt) sind nur für Programme gedacht.
        if (name === "" || name[0] === ".")
            continue;
        const f = m[name] || (m[name] = { name: name, stile: {}, fest: false });
        f.stile[(t[1] || "").trim() || "Regular"] = true;
        if (t[2] === "100" || t[2] === "90")
            f.fest = true;
    }
    return Object.keys(m).sort((a, b) => a.toLowerCase() < b.toLowerCase() ? -1 : a.toLowerCase() > b.toLowerCase() ? 1 : 0).map(k => ({ name: k, stile: Object.keys(m[k].stile).length, fest: m[k].fest }));
}

// Schriften nach Text filtern; nurFest: nur feste Breite. Die gewählte bleibt immer drin.
function filtere(liste, frage, nurFest, gewaehlt) {
    const f = falte(frage);
    return liste.filter(s => s.name === gewaehlt || (!nurFest || s.fest) && (f === "" || falte(s.name).indexOf(f) >= 0));
}

// Kleinschreibung ohne Umlaut-Unterschiede: „Größe" findet man mit „grosse" und „große".
function falte(t) {
    return String(t ?? "").toLowerCase().replace(/ß/g, "ss").replace(/ä/g, "a").replace(/ö/g, "o").replace(/ü/g, "u").replace(/[„“"”]/g, "").trim();
}

// Sucht in allen Seiten: Titel, Hilfetext, Auswahlwerte und Zwischenüberschrift, deutsch und englisch.
// Jedes Wort der Frage muss irgendwo vorkommen. Ergebnis: Seiten mit ihren Treffern, beste zuerst:
// [{ seite, de, en, symbol, punkte: [punkt + { seite }] }]
function suche(seiten, frage) {
    const woerter = falte(frage).split(/\s+/).filter(w => w !== "");
    if (woerter.length === 0)
        return [];
    const gruppen = [];
    for (const s of seiten) {
        const treffer = [];
        let kopf = null;
        for (const p of s.punkte) {
            if (p.art === "gruppe") {
                kopf = p;
                continue;
            }
            const titel = falte((p.de ?? "") + " " + (p.en ?? ""));
            const rest = [p.hde, p.hen, kopf?.de, kopf?.en, s.de, s.en].concat((p.werte ?? []).map(w => w[1] + " " + w[2])).map(falte).join(" ");
            let rang = 0;
            for (const w of woerter) {
                if (titel.indexOf(w) >= 0)
                    rang += (" " + titel).indexOf(" " + w) >= 0 ? 3 : 2;
                else if (rest.indexOf(w) >= 0)
                    rang += 1;
                else {
                    rang = 0;
                    break;
                }
            }
            if (rang > 0)
                treffer.push({ rang: rang, nr: treffer.length, punkt: Object.assign({ seite: s.id }, p) });
        }
        if (treffer.length > 0) {
            // Bei Gleichstand bleibt die Reihenfolge der Seite (sort ist in Qt nicht stabil).
            treffer.sort((a, b) => b.rang - a.rang || a.nr - b.nr);
            gruppen.push({ rang: treffer[0].rang, seite: s.id, de: s.de, en: s.en, symbol: s.symbol, punkte: treffer.map(t => t.punkt) });
        }
    }
    // Stabil nach dem besten Treffer: bei Gleichstand bleibt die Reihenfolge der Seitenleiste.
    return gruppen.map((g, i) => [g, i]).sort((a, b) => b[0].rang - a[0].rang || a[1] - b[1]).map(x => x[0]);
}
