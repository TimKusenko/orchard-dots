.pragma library
// Rechnungen für die heißen Ecken und die Fensterübersicht. Ohne Qt, damit tests/dock_test.sh sie prüfen kann.

var aktionen = ["nichts", "fenster", "schreibtisch", "mitteilungen", "sperren", "assistent", "uebersicht", "programme", "schnellzugriff"];

function gueltig(a) {
    return aktionen.indexOf(a) >= 0 ? a : "nichts";
}

// Welche Ecken bekommen einen Fühler? ecken: { untenLinks, untenRechts, obenLinks }.
// Oben links bleibt frei, wenn dort schon der Schnellzugriff aufgeht (schnellLinks).
function aktiv(an, ecken, schnellLinks) {
    if (!an || !ecken)
        return [];
    const l = [];
    for (const k of ["untenLinks", "untenRechts", "obenLinks"]) {
        if (k === "obenLinks" && schnellLinks)
            continue;
        const a = gueltig(ecken[k]);
        if (a !== "nichts")
            l.push({ ecke: k, aktion: a });
    }
    return l;
}

// Raster für n Fenster auf einer Fläche b×h: Spalten so, dass die Karten (16:10) möglichst groß werden.
function raster(n, b, h, luecke) {
    if (n <= 0 || b <= 0 || h <= 0)
        return { spalten: 0, zeilen: 0, breite: 0, hoehe: 0 };
    const l = luecke ?? 24;
    let best = { spalten: 1, zeilen: n, breite: 0, hoehe: 0 };
    for (let s = 1; s <= n; s++) {
        const z = Math.ceil(n / s);
        // Platz für Titel unter der Karte: 34 px
        let w = (b - (s - 1) * l) / s, hh = w * 10 / 16;
        const maxH = (h - (z - 1) * l) / z - 34;
        if (hh > maxH) {
            hh = maxH;
            w = hh * 16 / 10;
        }
        if (w > best.breite)
            best = { spalten: s, zeilen: z, breite: Math.floor(w), hoehe: Math.floor(hh) };
    }
    best.breite = Math.min(best.breite, 520);
    best.hoehe = Math.round(best.breite * 10 / 16);
    return best;
}
