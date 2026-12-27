// Läuft hinter orchard/apps/alltag/plan.js (ohne .pragma), siehe alltag_test.sh.
const fehler = [];
function gleich(name, ist, soll) {
    if (JSON.stringify(ist) !== JSON.stringify(soll))
        fehler.push(name + ": " + JSON.stringify(ist) + " statt " + JSON.stringify(soll));
}
gleich("minuten", minuten("2026-12-27T09:30:00", "2026-12-27"), 570);
gleich("minuten vortag", minuten("2026-12-26T22:00:00", "2026-12-27"), 0);
gleich("minuten folgetag", minuten("2026-12-28T01:00:00", "2026-12-27"), 1440);
gleich("uhr", [uhr(0), uhr(570), uhr(1440)], ["00:00", "09:30", "24:00"]);
gleich("lies", [lies("9"), lies("9:30"), lies("0930"), lies("9.30"), lies("25"), lies("x"), lies("24:00")], [540, 570, 570, 570, -1, -1, 1440]);
gleich("spalten allein", spalten([{ von: 60, bis: 120 }]), [{ spalte: 0, anzahl: 1 }]);
gleich("spalten überlappend", spalten([{ von: 60, bis: 120 }, { von: 90, bis: 150 }, { von: 200, bis: 230 }]),
    [{ spalte: 0, anzahl: 2 }, { spalte: 1, anzahl: 2 }, { spalte: 0, anzahl: 1 }]);
gleich("spalten wiederverwendet", spalten([{ von: 0, bis: 60 }, { von: 30, bis: 90 }, { von: 60, bis: 120 }]),
    [{ spalte: 0, anzahl: 2 }, { spalte: 1, anzahl: 2 }, { spalte: 0, anzahl: 2 }]);
gleich("frei sofort", frei([], 601, 60, 480), 615);
gleich("frei nach Termin", frei([{ von: 600, bis: 690 }], 600, 60, 480), 690);
gleich("frei Lücke zu klein", frei([{ von: 600, bis: 660 }, { von: 690, bis: 720 }], 600, 60, 480), 720);
gleich("frei früh", frei([], 120, 30, 480), 480);
gleich("frei voll", frei([{ von: 0, bis: 1440 }], 0, 30, 0), -1);
console.log(fehler.length ? fehler.join("\n") : "gut");
