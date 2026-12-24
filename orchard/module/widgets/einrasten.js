.pragma library

// Einrasten beim Ablegen eines Widgets: Kanten der anderen Karten, bündig oder mit Lücke daneben.

// Mögliche Stellen für die linke (bzw. obere) Kante einer Karte der Größe groesse neben den anderen.
// andere: [{ von, groesse }] auf derselben Achse.
function ziele(andere, groesse, luecke) {
    const l = [];
    for (const a of andere)
        l.push(a.von, a.von + a.groesse + luecke, a.von - groesse - luecke, a.von + a.groesse - groesse);
    return l;
}

// Die nächste Stelle innerhalb von weite, sonst null.
function naechste(wert, stellen, weite) {
    let beste = null;
    for (const z of stellen)
        if (Math.abs(z - wert) <= weite && (beste === null || Math.abs(z - wert) < Math.abs(beste - wert)))
            beste = z;
    return beste;
}
