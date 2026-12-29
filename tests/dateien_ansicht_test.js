// Wird hinter orchard/apps/dateien/Datum.js gehängt (ohne .pragma) und mit node ausgeführt.
const fehler = [];
function gleich(name, ist, soll) {
    if (JSON.stringify(ist) !== JSON.stringify(soll))
        fehler.push(name + ": " + JSON.stringify(ist) + " statt " + JSON.stringify(soll));
}
// „jetzt“: Dienstag, 29.12.2026, 10:00 Ortszeit
const jetzt = new Date(2026, 11, 29, 10, 0).getTime();
const s = (j, m, t, h, min) => new Date(j, m, t, h ?? 12, min ?? 0).getTime() / 1000;
gleich("tage heute/gestern nach Kalender", [tage(s(2026, 11, 29, 0, 1), jetzt), tage(s(2026, 11, 28, 23, 59), jetzt), tage(s(2026, 11, 22), jetzt)], [0, 1, 7]);
gleich("Zukunft ist negativ", tage(s(2026, 11, 30), jetzt) < 0, true);
gleich("art", [art(s(2026, 11, 29, 9), jetzt), art(s(2026, 11, 28), jetzt), art(s(2026, 11, 24), jetzt), art(s(2026, 11, 22), jetzt)], ["heute", "gestern", "wochentag", "datum"]);
gleich("gruppeDatum", [s(2026, 11, 29, 1), s(2026, 11, 28), s(2026, 11, 25), s(2026, 11, 10), s(2026, 2, 1), s(2025, 11, 31), 0, s(2027, 0, 5)].map(x => gruppeDatum(x, jetzt)),
    ["heute", "gestern", "woche", "monat", "jahr", "frueher", "ohne", "heute"]);
const l = [{ name: "b.jpg", art: "bild", zeit: s(2026, 11, 29) }, { name: "Ordner", art: "ordner", zeit: s(2020, 0, 1) }, { name: "a.jpg", art: "bild", zeit: s(2026, 11, 1) },
    { name: "x.unbekannt", art: "neuart", zeit: 0 }, { name: "t.txt", art: "text", zeit: s(2026, 11, 28) }];
gleich("aus lässt die Liste, wie sie ist", nachGruppen(l, "aus", jetzt), l);
gleich("nach Art: Ordner zuerst, Reihenfolge in der Gruppe bleibt", nachGruppen(l, "art", jetzt).map(e => e.name), ["Ordner", "t.txt", "b.jpg", "a.jpg", "x.unbekannt"]);
gleich("unbekannte Art zählt als Datei", gruppe(l[3], "art", jetzt), "datei");
gleich("nach Datum", nachGruppen(l, "datum", jetzt).map(e => e.name), ["b.jpg", "t.txt", "a.jpg", "Ordner", "x.unbekannt"]);
gleich("Liste bleibt unverändert", l[0].name, "b.jpg");
console.log(fehler.length ? fehler.join("\n") : "gut");
