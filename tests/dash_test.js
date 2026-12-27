// Läuft hinter wetterart.js und einrasten.js (Einrasten, Maße, Lage, Ablegen) (siehe dash_test.sh). Meldet „gut" oder die erste Abweichung.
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
    // Maße: Faktor je Größe, eigene Uhren mit eigenem Grundmaß.
    const m = masse("wetter", "karte", "gross", 250, 112);
    if (m.b !== 313 || m.h !== 140 || m.eigen)
        return "Maße groß: " + JSON.stringify(m);
    const u = masse("uhr", "analog", undefined, 250, 112);
    if (u.b !== 210 || u.h !== 210 || !u.eigen || u.faktor !== 1)
        return "Maße Zeigeruhr: " + JSON.stringify(u);
    // Lage: Anteil 0 = links/oben, 1 = rechts/unten bündig; außerhalb wird begrenzt.
    const l0 = lage(0, 0, 250, 112, 1366, 768, 48), l1 = lage(1, 1, 250, 112, 1366, 768, 48), l9 = lage(7, -3, 250, 112, 1366, 768, 48);
    if (l0.x !== 10 || l0.y !== 48 || l1.x !== 1106 || l1.y !== 646 || l9.x !== 1106 || l9.y !== 48)
        return "Lage: " + JSON.stringify([l0, l1, l9]);
    // Ablegen: aufs Raster, an den Rand, neben eine andere Karte, und zurück in Anteile.
    const a1 = ablegen(213, 99, 250, 112, [], 1366, 768, 48, 10, true, 20);
    if (a1.x !== 0.1825 || a1.y !== 0.1003)
        return "Raster: " + JSON.stringify(a1);
    const a2 = ablegen(1100, 640, 250, 112, [], 1366, 768, 48, 10, false, 20);
    if (a2.x !== 1 || a2.y !== 1)
        return "Rand: " + JSON.stringify(a2);
    const a3 = ablegen(375, 52, 250, 112, [{ x: 100, y: 48, b: 250, h: 112 }], 1366, 768, 48, 10, true, 20);
    const z3 = lage(a3.x, a3.y, 250, 112, 1366, 768, 48);
    if (z3.x !== 360 || z3.y !== 48)
        return "Nachbar: " + JSON.stringify(z3);
    const a4 = ablegen(375, 52, 250, 112, [{ x: 100, y: 48, b: 250, h: 112 }], 1366, 768, 48, 10, false, 20);
    if (lage(a4.x, a4.y, 250, 112, 1366, 768, 48).x === 360)
        return "rastet ohne Einrasten an Nachbarn";
    // Nie übereinander: Ablegen auf eine Karte rückt an die nächste freie Stelle.
    const k = [{ x: 100, y: 48, b: 250, h: 112 }];
    if (!ueberdeckt(200, 100, 250, 112, k) || ueberdeckt(360, 48, 250, 112, k) || ueberdeckt(100, 160, 250, 112, k))
        return "Überdeckung falsch";
    const a5 = ablegen(150, 60, 250, 112, k, 1366, 768, 48, 10, true, 20);
    const z5 = lage(a5.x, a5.y, 250, 112, 1366, 768, 48);
    if (ueberdeckt(z5.x, z5.y, 250, 112, k))
        return "liegt auf der anderen Karte: " + JSON.stringify(z5);
    const f = freiNahe(110, 60, 250, 112, k, 1366, 768, 48, 20);
    if (!f || f.y !== 170 || f.x !== 110)
        return "freie Stelle: " + JSON.stringify(f);
    if (freiNahe(10, 48, 250, 112, [{ x: 0, y: 0, b: 1366, h: 768 }], 1366, 768, 48, 20) !== null)
        return "voller Schirm";
    const an = anteil(1106, 646, 250, 112, 1366, 768, 48);
    if (an.x !== 1 || an.y !== 1)
        return "Anteil: " + JSON.stringify(an);
    // Kleiner Schirm: die gespeicherten Anteile der Vorgabe würden sich überdecken, anordnen rückt sie auseinander.
    const vorgabe = [[1, 0, 112], [1, 0.207, 112], [1, 0.521, 234], [0.763, 0, 234], [0.763, 0.521, 234]].map(v => ({ ax: v[0], ay: v[1], b: 250, h: v[2] }));
    for (const [sb, sh] of [[800, 600], [1024, 600], [1366, 768]]) {
        const o = anordnen(vorgabe, sb, sh, 48, 20), da = [];
        for (let i = 0; i < o.length; i++) {
            if (o[i] === null)
                continue;
            if (ueberdeckt(o[i].x, o[i].y, 250, vorgabe[i].h, da))
                return "anordnen überdeckt auf " + sb + "×" + sh + ": " + JSON.stringify(o);
            da.push({ x: o[i].x, y: o[i].y, b: 250, h: vorgabe[i].h });
        }
    }
    // Wo alles passt, bleibt jede Karte genau an ihrer gespeicherten Stelle.
    const gross = anordnen(vorgabe, 1366, 768, 48, 20);
    if (gross.some((p, i) => JSON.stringify(p) !== JSON.stringify(lage(vorgabe[i].ax, vorgabe[i].ay, 250, vorgabe[i].h, 1366, 768, 48))))
        return "anordnen verschiebt ohne Not: " + JSON.stringify(gross);
    if (anordnen([{ ax: 0, ay: 0, b: 900, h: 700 }, { ax: 0, ay: 0, b: 900, h: 700 }], 1000, 760, 48, 20)[1] !== null)
        return "ohne Platz nicht weggelassen";
    return "gut";
}
console.log(los());
