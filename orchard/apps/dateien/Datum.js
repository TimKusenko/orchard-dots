.pragma library

// Zeitangaben und Gruppen für Dateien – reine Rechnung ohne Qt, damit sie sich mit node prüfen lässt.

// Wie viele Kalendertage ein Zeitpunkt (Sekunden) vor „jetzt“ (Millisekunden) liegt: 0 heute, 1 gestern,
// negativ in der Zukunft. Nach Kalendertagen, nicht nach 24-Stunden-Stücken: gestern 23:59 ist „gestern“.
function tage(sek, jetzt) {
    const a = new Date(sek * 1000), b = new Date(jetzt);
    const t0 = Date.UTC(a.getFullYear(), a.getMonth(), a.getDate());
    const t1 = Date.UTC(b.getFullYear(), b.getMonth(), b.getDate());
    return Math.round((t1 - t0) / 86400000);
}

// Gruppen nach Datum, in dieser Reihenfolge: heute, gestern, letzte 7 Tage, letzte 30 Tage, dieses Jahr, früher, ohne Datum.
var datumGruppen = ["heute", "gestern", "woche", "monat", "jahr", "frueher", "ohne"];
function gruppeDatum(sek, jetzt) {
    if (!sek)
        return "ohne";
    const t = tage(sek, jetzt);
    if (t <= 0)
        return "heute";
    if (t === 1)
        return "gestern";
    if (t < 7)
        return "woche";
    if (t < 30)
        return "monat";
    return new Date(sek * 1000).getFullYear() === new Date(jetzt).getFullYear() ? "jahr" : "frueher";
}

// Gruppen nach Art: Ordner zuerst, dann was man am häufigsten sucht.
var artGruppen = ["ordner", "dokument", "pdf", "text", "bild", "video", "musik", "archiv", "programm", "datei", "besonders", "kaputt"];

function gruppe(e, nach, jetzt) {
    return nach === "datum" ? gruppeDatum(e.zeit, jetzt) : nach === "art" ? (artGruppen.indexOf(e.art) >= 0 ? e.art : "datei") : "";
}

// Stabil nach Gruppen ordnen: innerhalb einer Gruppe bleibt die Sortierung, wie sie war.
function nachGruppen(l, nach, jetzt) {
    if (nach !== "datum" && nach !== "art")
        return l;
    const folge = nach === "datum" ? datumGruppen : artGruppen;
    return l.map((e, i) => ({ e: e, i: i, r: folge.indexOf(gruppe(e, nach, jetzt)) })).sort((x, y) => x.r - y.r || x.i - y.i).map(x => x.e);
}

// Wie eine Zeitangabe lauten soll: „heute“, „gestern“, Wochentag (innerhalb der letzten 6 Tage) oder Datum.
function art(sek, jetzt) {
    const t = tage(sek, jetzt);
    return t === 0 ? "heute" : t === 1 ? "gestern" : t > 1 && t < 7 ? "wochentag" : "datum";
}
