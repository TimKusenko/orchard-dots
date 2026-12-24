// Läuft mit node hinter Runden.js (siehe rechner_test.sh).
const faelle = [
    [39.37007874015748, 39.3701, 4],
    [3.280839895013123, 3.2808, 4],
    [1000, 1000, 0],
    [2.5, 2.5, 1],
    [0.0393700787, 0.03937, 5],
    [0.000621371, 0.0006214, 7],
    [-12.3456789, -12.3457, 4],
    [0, 0, 0]
];
const fehler = [];
for (const [ein, wert, stellen] of faelle) {
    const r = knapp(ein);
    if (!r || r.wert !== wert || r.stellen !== stellen)
        fehler.push(ein + " → " + JSON.stringify(r));
}
if (knapp(NaN) !== null || knapp(Infinity) !== null)
    fehler.push("NaN/Infinity");
console.log(fehler.length ? fehler.join("\n") : "gut");
