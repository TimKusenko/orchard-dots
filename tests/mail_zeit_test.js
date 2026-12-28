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
// Gruppen: 25.12.2026 ist ein Freitag
gleich(gruppe(s(new Date(2026, 11, 25, 9, 0)), true, jetzt), "Heute", "Gruppe heute");
gleich(gruppe(s(new Date(2026, 11, 24, 9, 0)), true, jetzt), "Gestern", "Gruppe gestern");
gleich(gruppe(s(new Date(2026, 11, 21, 9, 0)), true, jetzt), "Diese Woche", "Gruppe Montag dieser Woche");
gleich(gruppe(s(new Date(2026, 11, 20, 9, 0)), true, jetzt), "Letzte Woche", "Gruppe Sonntag davor");
gleich(gruppe(s(new Date(2026, 11, 14, 9, 0)), false, jetzt), "Last Week", "Gruppe Montag davor en");
gleich(gruppe(s(new Date(2026, 11, 13, 9, 0)), true, jetzt), "Dezember", "Gruppe Monat");
gleich(gruppe(s(new Date(2025, 10, 3, 9, 0)), true, jetzt), "November 2025", "Gruppe älteres Jahr");
gleich(gruppe(s(new Date(2026, 11, 26, 9, 0)), true, jetzt), "Heute", "Gruppe Zukunft zählt als heute");
console.log(fehler.length === 0 ? "gut" : fehler.join("\n"));
