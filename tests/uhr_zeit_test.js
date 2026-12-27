// Wird hinter orchard/apps/uhr/zeit.js gehängt (ohne .pragma) und mit node ausgeführt.
const fehler = [];
function gleich(name, ist, soll) {
    if (JSON.stringify(ist) !== JSON.stringify(soll))
        fehler.push(name + ": " + JSON.stringify(ist) + " statt " + JSON.stringify(soll));
}
gleich("dauer kurz", dauer(83000, false), "01:23");
gleich("dauer Stunden", dauer(3723000, false), "1:02:03");
gleich("dauer Hundertstel", dauer(61234, true), "01:01,23");
const j = Date.UTC(2026, 11, 24, 23, 30);
gleich("inZone Tokio (+9) morgen", inZone(j, 540, 0), { h: 8, m: 30, s: 0, tag: 1 });
gleich("inZone New York (−5) heute", inZone(j, -300, 0), { h: 18, m: 30, s: 0, tag: 0 });
gleich("unterschied", [unterschied(0, true), unterschied(480, true), unterschied(-330, false)], ["Gleiche Zeit", "+8 Std.", "−5:30 h"]);
const s = sonne(Date.UTC(2026, 5, 21, 12, 0));
gleich("Sonne im Juni über dem Wendekreis", Math.round(s.dekl), 23);
gleich("Mittag über Greenwich", Math.round(s.laenge), 0);
gleich("Tag in Berlin, Nacht in Sydney", [hell(52.5, 13.4, s) > 0, hell(-33.9, 151.2, s) > 0], [true, false]);
gleich("tageText", [tageText([], true), tageText([1, 2, 3, 4, 5], true), tageText([0, 6], false), tageText([0, 1, 2, 3, 4, 5, 6], true), tageText([3, 1], true)],
    ["Einmal", "Werktags", "Weekends", "Jeden Tag", "Mo, Mi"]);
gleich("bis", [bis(7 * 3600000 + 12 * 60000, true), bis(30000, false)], ["in 7 Std. 12 Min.", "in 1 min"]);
console.log(fehler.length ? fehler.join("\n") : "gut");
