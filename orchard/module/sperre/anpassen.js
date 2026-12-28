.pragma library
// Sperrbildschirm anpassen: wohin rastet ein gezogenes Teil ein? fx, fy = Lage beim Loslassen als Anteil (0–1)
// von Breite und Höhe. Ohne Qt, damit tests/sperre_anpassen_test.sh es mit node prüfen kann.

// Uhr: linkes/rechtes Drittel → links/rechts, sonst obere Hälfte oben, darunter Mitte.
function uhrLage(fx, fy) {
    if (!(fx >= 0 && fx <= 1) || !(fy >= 0 && fy <= 1))
        return "oben";
    if (fx < 0.33)
        return "links";
    if (fx > 0.67)
        return "rechts";
    return fy < 0.3 ? "oben" : "mitte";
}

// Passwortfeld: linkes Drittel → links, sonst unteres Viertel unten, darüber Mitte.
function feldLage(fx, fy) {
    if (!(fx >= 0 && fx <= 1) || !(fy >= 0 && fy <= 1))
        return "unten";
    if (fx < 0.33)
        return "links";
    return fy > 0.72 ? "unten" : "mitte";
}
