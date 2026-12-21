.pragma library
// Raster des Kontrollzentrums: feste Spalten aus gleich großen Quadraten. Reine Rechnung ohne Qt,
// damit tests/schnellzugriff_test.sh sie mit node prüfen kann.

// Breite und Höhe in Feldern. Regler sind immer so breit wie das ganze Raster.
function mass(art, groesse, spalten) {
    if (art === "regler")
        return [spalten, 1];
    const m = ({ klein: [1, 1], breit: [2, 1], gross: [2, 2] })[groesse] || [1, 1];
    return [Math.min(m[0], spalten), m[1]];
}

// liste: [{ id, art, groesse }]. Jede Kachel kommt auf den ersten freien Platz (Zeile für Zeile),
// so entstehen möglichst wenige Lücken. Ergebnis: { plan: { id: { x, y, b, h } }, zeilen }.
function lege(liste, spalten) {
    const voll = [], plan = {};
    const frei = (x, y, b, h) => {
        for (let j = y; j < y + h; j++)
            for (let i = x; i < x + b; i++)
                if (voll[j] && voll[j][i])
                    return false;
        return true;
    };
    for (const e of liste) {
        const [b, h] = mass(e.art, e.groesse, spalten);
        let x = 0, y = 0;
        while (!frei(x, y, b, h))
            if (++x + b > spalten) {
                x = 0;
                y++;
            }
        for (let j = y; j < y + h; j++) {
            voll[j] = voll[j] || [];
            for (let i = x; i < x + b; i++)
                voll[j][i] = true;
        }
        plan[e.id] = { x: x, y: y, b: b, h: h };
    }
    return { plan: plan, zeilen: voll.length };
}
