// Läuft hinter wetterart.js und einrasten.js (siehe dash_test.sh). Meldet „gut" oder die erste Abweichung.
function los() {
    // Wettercodes → Symbolart
    const faelle = [[0, "klar"], [1, "teils"], [2, "teils"], [3, "wolke"], [45, "nebel"], [48, "nebel"], [51, "niesel"], [57, "niesel"],
        [61, "regen"], [67, "regen"], [71, "schnee"], [77, "schnee"], [80, "regen"], [85, "schnee"], [86, "schnee"], [95, "gewitter"], [99, "gewitter"]];
    for (const [c, a] of faelle)
        if (art(c) !== a)
            return "Code " + c + ": " + art(c) + " statt " + a;
    // Einrasten: rechts daneben mit Lücke, bündig, außerhalb der Weite nichts.
    const andere = [{ von: 100, groesse: 250 }];
    const z = ziele(andere, 250, 10);
    if (JSON.stringify(z) !== "[100,360,-160,100]")
        return "Ziele: " + JSON.stringify(z);
    if (naechste(352, z, 16) !== 360)
        return "rastet nicht neben der Karte ein";
    if (naechste(108, z, 16) !== 100)
        return "rastet nicht bündig ein";
    if (naechste(200, z, 16) !== null)
        return "rastet ohne Nähe ein";
    if (naechste(5, [], 16) !== null)
        return "leere Liste";
    return "gut";
}
console.log(los());
