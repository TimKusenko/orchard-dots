// Läuft hinter orchard/apps/alltag/sport.js (ohne .pragma), siehe alltag_test.sh.
const fehler = [];
function gleich(name, ist, soll) {
    if (JSON.stringify(ist) !== JSON.stringify(soll))
        fehler.push(name + ": " + JSON.stringify(ist) + " statt " + JSON.stringify(soll));
}
gleich("montag", [montag("2026-12-28"), montag("2027-01-03"), montag("2026-12-31")], ["2026-12-28", "2026-12-28", "2026-12-28"]);
gleich("plusTage über Jahresende", plusTage("2026-12-30", 3), "2027-01-02");
const plan = { einheiten: [
    { woche: 1, datum: "2026-12-28", stand: "erledigt", dauer: 30 },
    { woche: 1, datum: "2026-12-30", stand: "offen", dauer: 40 },
    { woche: 2, datum: "2027-01-04", stand: "offen", dauer: 30 }] };
const w = woche(plan, "2026-12-31");
gleich("woche: sieben Tage", w.map(t => t.datum.slice(8)), ["28", "29", "30", "31", "01", "02", "03"]);
gleich("woche: Einheiten am Tag", w.map(t => t.einheiten.length), [1, 0, 1, 0, 0, 0, 0]);
gleich("woche ohne Plan", woche(null, "2026-12-31").length, 7);
const ws = wochen(plan);
gleich("wochen", ws.map(x => [x.woche, x.von, x.bis, x.einheiten.length, x.erledigt]), [[1, "2026-12-28", "2027-01-03", 2, 1], [2, "2027-01-04", "2027-01-10", 1, 0]]);
gleich("zielAnteil", [zielAnteil({ art: "kmMonat", wert: 50, ist: 25 }), zielAnteil({ art: "kmMonat", wert: 50, ist: 80 }), zielAnteil({ art: "termin" }), zielAnteil({ art: "kmMonat", wert: 50 })], [0.5, 1, -1, -1]);
gleich("tagKurz", [tagKurz(0, true), tagKurz(6, false), tagKurz(9, true)], ["Mo", "Sun", ""]);
console.log(fehler.length ? fehler.join("\n") : "gut");
