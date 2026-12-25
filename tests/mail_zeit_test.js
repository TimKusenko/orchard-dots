// Wird an orchard/apps/mail/Zeit.js angehängt (ohne .pragma) und mit node ausgeführt.
const fehler = [];
const gleich = (a, b, was) => { if (a !== b) fehler.push(was + ": " + JSON.stringify(a) + " statt " + JSON.stringify(b)); };
const jetzt = new Date(2026, 11, 25, 15, 0);
const s = d => Math.floor(d.getTime() / 1000);
gleich(kurz(s(new Date(2026, 11, 25, 9, 5)), true, jetzt), "09:05", "heute");
gleich(kurz(s(new Date(2026, 11, 24, 23, 59)), true, jetzt), "Gestern", "gestern");
gleich(kurz(s(new Date(2026, 11, 24, 23, 59)), false, jetzt), "Yesterday", "gestern en");
gleich(kurz(s(new Date(2026, 11, 21, 12, 0)), true, jetzt), "Montag", "Wochentag");
gleich(kurz(s(new Date(2026, 10, 3, 12, 0)), true, jetzt), "03.11.26", "älter");
gleich(initialen("Anna Beispiel", "anna@example.net"), "AB", "Initialen Name");
gleich(initialen("", "bert@example.net"), "B", "Initialen Adresse");
gleich(farbe("x@example.net"), farbe("X@example.net"), "Farbe unabhängig von Groß/klein");
gleich(groesse(2048, true), "2 KB", "Größe KB");
gleich(groesse(1572864, true), "1,5 MB", "Größe MB de");
console.log(fehler.length === 0 ? "gut" : fehler.join("\n"));
