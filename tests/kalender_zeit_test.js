// Wird hinter orchard/apps/kalender/zeit.js gehängt (ohne .pragma) und mit node ausgeführt.
const fehler = [];
function gleich(name, ist, soll) {
    if (JSON.stringify(ist) !== JSON.stringify(soll))
        fehler.push(name + ": " + JSON.stringify(ist) + " statt " + JSON.stringify(soll));
}
const d = new Date(2026, 11, 24, 15, 30);
gleich("tagText", tagText(d), "2026-12-24");
gleich("zeitText", zeitText(d), "2026-12-24T15:30");
gleich("lies Tag", lies("2026-12-24").getDate(), 24);
gleich("lies Zeit", lies("2026-12-24T15:30").getHours(), 15);
gleich("Woche ab Montag", tagText(wochenStart(d, 1)), "2026-12-21");
gleich("Woche ab Sonntag", tagText(wochenStart(d, 0)), "2026-12-20");
gleich("KW 52", kw(d), 52);
gleich("KW 1 (2027-01-04)", kw(new Date(2027, 0, 4)), 1);
gleich("KW 53 (2026-12-31)", kw(new Date(2026, 11, 31)), 53);
gleich("Monat +1 am 31.", tagText(plusMonate(new Date(2026, 0, 31), 1)), "2026-02-28");
const b = bereich("monat", d, 1);
gleich("Monatsbereich", [tagText(b[0]), tagText(b[1])], ["2026-11-30", "2027-01-11"]);
gleich("Jahr blättern", tagText(schritt("jahr", d, 1)), "2027-12-01");
// Überschneidungen: zwei Termine nebeneinander, der dritte wieder allein
const t = [
    { beginn: "2026-12-24T09:00", ende: "2026-12-24T10:00", ganztag: false },
    { beginn: "2026-12-24T09:30", ende: "2026-12-24T11:00", ganztag: false },
    { beginn: "2026-12-24T12:00", ende: "2026-12-24T13:00", ganztag: false },
    { beginn: "2026-12-24", ende: "2026-12-25", ganztag: true },
    { beginn: "2026-12-23T20:00", ende: "2026-12-26T08:00", ganztag: false }
];
const l = lege(t, d);
gleich("lege: Anzahl ohne ganztägig/mehrtägig", l.length, 3);
gleich("lege: Spalten", l.map(x => [x.oben, x.spalte, x.spalten]), [[540, 0, 2], [570, 1, 2], [720, 0, 1]]);
gleich("amTag", amTag(t, d).length, 5);
gleich("amTag 25.", amTag(t, new Date(2026, 11, 25)).length, 1);
const ba = balken(t, wochenStart(d, 1), 7);
gleich("balken", ba.map(x => [x.von, x.bis, x.reihe]), [[2, 5, 0], [3, 3, 1]]);
gleich("runde", runde(37, 15), 30);
gleich("spanne", spanne(t[1]), "09:30 – 11:00");
// Puffer: Woche lädt zwei Wochen davor und danach, Jahr genau das Jahr
const pw = puffer("woche", new Date(2026, 11, 28), new Date(2027, 0, 4));
gleich("puffer Woche", [tagText(pw[0]), tagText(pw[1])], ["2026-12-14", "2027-01-18"]);
const pj = puffer("jahr", new Date(2026, 0, 1), new Date(2027, 0, 1));
gleich("puffer Jahr", [tagText(pj[0]), tagText(pj[1])], ["2026-01-01", "2027-01-01"]);
// Freie Zeit zwischen 8 und 20 Uhr, Lücken ab 30 Minuten (09:00–10:00 und 09:30–11:00 überlappen)
gleich("frei", frei(t, d, 480, 1200, 30), [[480, 540], [660, 720], [780, 1200]]);
// Liste: Tage mit Terminen, ganztägige zuerst
const nt = nachTagen(t, new Date(2026, 11, 24), new Date(2026, 11, 27));
gleich("nachTagen", nt.map(x => [tagText(x.tag), x.termine.length]), [["2026-12-24", 5], ["2026-12-25", 1], ["2026-12-26", 1]]);
gleich("nachTagen ganztägig zuerst", nt[0].termine[0].ganztag, true);
console.log(fehler.length ? fehler.join("\n") : "gut");
