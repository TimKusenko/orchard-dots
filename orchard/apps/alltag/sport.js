.pragma library
// Rechnungen für den Sport-Bereich (ohne Oberfläche, in tests/alltag_sport_test.js geprüft).

// Montag der Woche eines ISO-Datums (als ISO)
function montag(iso) {
    const d = new Date(Date.UTC(Number(iso.slice(0, 4)), Number(iso.slice(5, 7)) - 1, Number(iso.slice(8, 10))));
    d.setUTCDate(d.getUTCDate() - (d.getUTCDay() + 6) % 7);
    return d.toISOString().slice(0, 10);
}

function plusTage(iso, n) {
    const d = new Date(Date.UTC(Number(iso.slice(0, 4)), Number(iso.slice(5, 7)) - 1, Number(iso.slice(8, 10))));
    d.setUTCDate(d.getUTCDate() + n);
    return d.toISOString().slice(0, 10);
}

// Sieben Tage der Woche von `heute` mit den Einheiten des Plans → [{datum, tag 0…6, einheiten: […]}]
function woche(plan, heute) {
    const mo = montag(heute);
    const aus = [];
    for (let i = 0; i < 7; i++)
        aus.push({ datum: plusTage(mo, i), tag: i, einheiten: [] });
    for (const e of (plan ? plan.einheiten : [])) {
        const i = aus.findIndex(t => t.datum === e.datum);
        if (i >= 0)
            aus[i].einheiten.push(e);
    }
    return aus;
}

// Einheiten nach Wochen → [{woche, von, bis, einheiten, erledigt}]
function wochen(plan) {
    const aus = [];
    for (const e of (plan ? plan.einheiten : [])) {
        let w = aus.find(x => x.woche === e.woche);
        if (!w) {
            w = { woche: e.woche, von: montag(e.datum), bis: plusTage(montag(e.datum), 6), einheiten: [], erledigt: 0 };
            aus.push(w);
        }
        w.einheiten.push(e);
        if (e.stand === "erledigt")
            w.erledigt++;
    }
    return aus.sort((a, b) => a.woche - b.woche);
}

// Anteil 0…1 eines Ziels (ohne Wert oder ohne Messung: -1)
function zielAnteil(z) {
    if (z.art === "termin" || !z.wert || z.ist === undefined)
        return -1;
    return Math.max(0, Math.min(1, z.ist / z.wert));
}

const TAGE_DE = ["Mo", "Di", "Mi", "Do", "Fr", "Sa", "So"];
const TAGE_EN = ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"];
function tagKurz(i, deutsch) {
    return (deutsch ? TAGE_DE : TAGE_EN)[i] ?? "";
}
