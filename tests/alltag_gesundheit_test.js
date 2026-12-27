// Läuft hinter orchard/apps/alltag/gesundheit.js (ohne .pragma), siehe alltag_test.sh.
const fehler = [];
function gleich(name, ist, soll) {
    if (JSON.stringify(ist) !== JSON.stringify(soll))
        fehler.push(name + ": " + JSON.stringify(ist) + " statt " + JSON.stringify(soll));
}
const tage = [{ datum: "2026-03-01", schritte: 9000 }, { datum: "2026-03-02" }, { datum: "2026-03-03", schritte: 8500 },
              { datum: "2026-03-04", schritte: 8100 }, { datum: "2026-03-05", schritte: 300 }];
gleich("säulen", saeulen(tage, "schritte", d => d.slice(8)).map(s => s.wert), [9000, null, 8500, 8100, 300]);
const lang = [];
for (let i = 0; i < 140; i++)
    lang.push({ datum: "x" + i, schritte: i < 7 ? 100 : 700 });
gleich("säulen als Wochen", [saeulen(lang, "schritte", (d, w) => w ? "W" : "T").length, saeulen(lang, "schritte", (d, w) => w ? "W" : "T")[0]], [20, { wert: 100, text: "W" }]);
gleich("mittel", mittel(tage, "schritte"), 6475);
gleich("mittel leer", mittel(tage, "schlaf"), null);
gleich("zielTage", zielTage(tage, "schritte", 8000), { erreicht: 3, gemessen: 4 });
gleich("serie (heute zählt nicht dagegen)", serie(tage, "schritte", 8000), 2);
gleich("punkte", punkte([{ datum: "2026-03-01", wert: 80 }, { datum: "2026-03-05", wert: 79 }, { datum: "2026-02-01", wert: 90 }], "2026-03-01", "2026-03-05"),
       [{ x: 0, wert: 80, datum: "2026-03-01" }, { x: 1, wert: 79, datum: "2026-03-05" }]);
gleich("dauer", [dauer(45), dauer(425)], ["45 min", "7 h 05"]);
gleich("tempo", [tempo(1890, 5200), tempo(100, 50)], ["6:03 /km", ""]);
gleich("wochenbeginn", [wochenbeginn("2026-03-04"), wochenbeginn("2026-03-02"), wochenbeginn("2026-03-08")], ["2026-03-02", "2026-03-02", "2026-03-02"]);
gleich("wochen", wochen([{ beginn: "2026-03-03T18:00:00+01:00", dauer: 1800 }, { beginn: "2026-02-24T08:00:00+01:00", dauer: 3600 },
                         { beginn: "2025-01-01T08:00:00+01:00", dauer: 3600 }], "2026-03-04", 2),
       [{ woche: "2026-02-23", minuten: 60 }, { woche: "2026-03-02", minuten: 30 }]);
gleich("art", [art("rad")[0], art("unbekannt")[1]], ["directions_bike", "Training"]);
console.log(fehler.length ? fehler.join("\n") : "gut");
