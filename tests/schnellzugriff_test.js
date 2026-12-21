// Läuft hinter raster.js und rand.js (siehe schnellzugriff_test.sh). Meldet „gut" oder die erste Abweichung.
function los() {
    const k = (id, art, groesse) => ({ id: id, art: art, groesse: groesse });
    const ort = (r, id) => JSON.stringify(r.plan[id]);
    // Die Vorgabe: zwei breite, vier kleine, zwei Regler, Musik groß, ein breiter, zwei kleine.
    const vorgabe = [k("wlan", "", "breit"), k("bt", "", "breit"), k("a", "", "klein"), k("b", "", "klein"), k("c", "", "klein"), k("d", "", "klein"),
        k("hell", "regler", "breit"), k("ton", "regler", "breit"), k("musik", "musik", "gross"), k("profil", "", "breit"), k("foto", "", "klein"), k("timer", "", "klein")];
    let r = lege(vorgabe, 4);
    if (r.zeilen !== 6)
        return "Vorgabe mit Musik: " + r.zeilen + " Zeilen statt 6";
    if (ort(r, "ton") !== '{"x":0,"y":3,"b":4,"h":1}')
        return "Ton-Regler nicht volle Breite: " + ort(r, "ton");
    if (ort(r, "musik") !== '{"x":0,"y":4,"b":2,"h":2}' || ort(r, "profil") !== '{"x":2,"y":4,"b":2,"h":1}' || ort(r, "timer") !== '{"x":3,"y":5,"b":1,"h":1}')
        return "Musik und Nachbarn: " + ort(r, "musik") + ort(r, "profil") + ort(r, "timer");
    // Ohne Musik bleibt nichts leer: fünf volle Zeilen.
    r = lege(vorgabe.filter(e => e.id !== "musik"), 4);
    if (r.zeilen !== 5 || ort(r, "timer") !== '{"x":3,"y":4,"b":1,"h":1}')
        return "Vorgabe ohne Musik: " + r.zeilen + " " + ort(r, "timer");
    // Was vor der Musik steht, bleibt immer am selben Platz.
    for (const id of ["wlan", "bt", "a", "d", "hell", "ton"])
        if (ort(lege(vorgabe, 4), id) !== ort(r, id))
            return id + " springt, wenn Musik kommt";
    // Ein kleines füllt die Lücke neben einem breiten; unbekannte Größe gilt als klein.
    r = lege([k("x", "", "breit"), k("y", "", "breit"), k("z", "", "breit"), k("q", "", "klein"), k("w", "", "???")], 4);
    if (ort(r, "q") !== '{"x":2,"y":1,"b":1,"h":1}' || ort(r, "w") !== '{"x":3,"y":1,"b":1,"h":1}')
        return "Lücke nicht gefüllt: " + ort(r, "q") + ort(r, "w");
    if (lege([], 4).zeilen !== 0)
        return "leeres Raster hat Zeilen";
    if (JSON.stringify(mass("", "gross", 1)) !== "[1,2]")
        return "zu breit für das Raster";
    // Fühler: Dicke und Nachsicht.
    const d = [[5, false, -1, 5], [5, true, 8, 5], [8, true, 8, 7], [5, true, 0, 2], [5, true, 2, 2], [5, true, -1, 5], [99, false, -1, 8], [0, false, -1, 5], [1, false, -1, 2], ["x", true, 4, 3]];
    for (const [w, o, l, soll] of d)
        if (dicke(w, o, l) !== soll)
            return "dicke(" + w + "," + o + "," + l + ") = " + dicke(w, o, l) + " statt " + soll;
    if (entscheide(true, false) !== "auf" || entscheide(true, true) !== "auf" || entscheide(false, true) !== "warten" || entscheide(false, false) !== "nichts")
        return "entscheide falsch";
    return "gut";
}
console.log(los());
