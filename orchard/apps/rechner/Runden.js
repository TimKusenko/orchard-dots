.pragma library
// Ergebnisse für Menschen: höchstens 4 Nachkommastellen, kleine Zahlen mit 4 gültigen Stellen,
// Nullen am Ende fallen weg. → { wert, stellen } oder null. Den genauen Wert gibt es per Klick (Kopieren).
function knapp(v) {
    if (typeof v !== "number" || !isFinite(v))
        return null;
    const a = Math.abs(v);
    if (a === 0)
        return { wert: 0, stellen: 0 };
    let stellen = a >= 1 ? 4 : Math.min(12, 3 - Math.floor(Math.log10(a)));
    const w = Number(v.toFixed(stellen));
    while (stellen > 0 && Number(w.toFixed(stellen - 1)) === w)
        stellen--;
    return { wert: w, stellen: stellen };
}
