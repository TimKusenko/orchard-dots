// Läuft hinter wetterart.js und himmel.js (siehe wetter_test.sh). Meldet „gut" oder die erste Abweichung.
function los() {
    const nah = (a, b) => Math.abs(a - b) < 1e-6;
    // Uhrzeiten und Ortszeit
    if (minuten("07:45") !== 465 || minuten("25:00") !== -1 || minuten("") !== -1 || minuten(undefined) !== -1)
        return "minuten";
    const mitternachtUtc = Date.UTC(2026, 11, 25, 0, 0);
    if (ortMinuten(mitternachtUtc, 3600) !== 60 || ortMinuten(mitternachtUtc, -3600) !== 1380 || ortMinuten(mitternachtUtc + 90 * 60000, 0) !== 90)
        return "ortMinuten: " + [ortMinuten(mitternachtUtc, 3600), ortMinuten(mitternachtUtc, -3600)];
    // Tageszeit: mittags Tag ohne Glut, nachts nichts, am Untergang Glut und halber Tag
    const mittag = lage(12 * 60, 8 * 60, 16 * 60), nacht = lage(23 * 60, 8 * 60, 16 * 60), abend = lage(16 * 60, 8 * 60, 16 * 60);
    if (mittag.tag !== 1 || mittag.glut !== 0 || !nah(mittag.anteil, 0.5) || mittag.morgen)
        return "mittag: " + JSON.stringify(mittag);
    if (nacht.tag !== 0 || nacht.glut !== 0 || nacht.anteil !== 1)
        return "nacht: " + JSON.stringify(nacht);
    if (!nah(abend.tag, 0.5) || abend.glut !== 1 || abend.morgen)
        return "abend: " + JSON.stringify(abend);
    if (!lage(8 * 60 + 10, 8 * 60, 16 * 60).morgen || lage(8 * 60 + 10, 8 * 60, 16 * 60).glut <= 0.5)
        return "morgen";
    const ohne = lage(12 * 60, -1, -1);
    if (ohne.auf !== 420 || ohne.unter !== 1140 || ohne.tag !== 1)
        return "ohne Sonnenzeiten: " + JSON.stringify(ohne);
    // Wetterlagen: Regen regnet, Schnee schneit, Gewitter blitzt, klar ohne Wolken, nachts Sterne statt Sonne
    const h = (code, l, dunkel) => himmel(art(code), code, l, dunkel !== false);
    const klar = h(0, mittag), sterne = h(0, nacht), regen = h(65, mittag), niesel = h(51, mittag), schnee = h(75, nacht), gewitter = h(95, mittag), nebel = h(45, mittag);
    if (klar.regen || klar.schnee || klar.wolken > 0.1 || klar.sonne !== 1 || klar.sterne !== 0 || klar.blitz)
        return "klar: " + JSON.stringify(klar);
    if (sterne.sonne !== 0 || sterne.sterne !== 1)
        return "sternenklar: " + JSON.stringify(sterne);
    if (regen.regen !== 1 || niesel.regen >= regen.regen || regen.sonne !== 0 || regen.schnee !== 0)
        return "regen: " + JSON.stringify([regen, niesel]);
    if (schnee.schnee !== 1 || schnee.regen !== 0)
        return "schnee: " + JSON.stringify(schnee);
    if (!gewitter.blitz || gewitter.regen <= 0.5)
        return "gewitter: " + JSON.stringify(gewitter);
    if (nebel.nebel !== 1)
        return "nebel";
    // Farben: Tag heller und blauer als Nacht, Abendrot unten warm, hell aufgehellt, alles im Bereich 0…1
    const hell = f => f[0] * 0.3 + f[1] * 0.59 + f[2] * 0.11;
    if (hell(klar.oben) <= hell(sterne.oben) || klar.oben[2] <= klar.oben[0])
        return "Tag nicht heller als Nacht";
    const rot = h(0, abend);
    if (rot.unten[0] <= rot.unten[2])
        return "kein Abendrot: " + rot.unten;
    if (h(3, abend).unten[0] - h(3, abend).unten[2] >= rot.unten[0] - rot.unten[2])
        return "Abendrot hinter Wolken zu stark";
    if (hell(h(0, mittag, false).unten) <= hell(klar.unten) + 0.2)
        return "helle Oberfläche nicht aufgehellt";
    for (const x of [klar, sterne, regen, schnee, gewitter, nebel, rot, h(2, abend, false)])
        for (const f of [x.oben, x.unten, x.wolkeFarbe])
            if (f.some(v => !(v >= 0 && v <= 1)))
                return "Farbe außerhalb: " + f;
    // Hinweise
    const st = (codes, regenL, grad) => codes.map((c, i) => ({ uhr: String((14 + i) % 24).padStart(2, "0"), code: c, regen: regenL ? regenL[i] : 0, genau: grad ? grad[i] : 10 }));
    let x = hinweis(st([1, 2, 3, 61, 63, 3]), art);
    if (!x || x[0] !== "Regen ab etwa 17 Uhr" || x[1] !== "Rain likely from 17:00" || x[2] !== "rainy")
        return "Regen ab: " + x;
    x = hinweis(st([61, 61, 3, 2]), art);
    if (!x || x[0] !== "Regen hört gegen 16 Uhr auf")
        return "Regen hört auf: " + x;
    x = hinweis(st([63, 63, 63]), art);
    if (!x || x[0] !== "Regen hält an")
        return "Regen hält an: " + x;
    x = hinweis(st([1, 61, 95]), art);
    if (!x || x[0] !== "Gewitter ab etwa 16 Uhr" || x[2] !== "thunderstorm")
        return "Gewitter: " + x;
    x = hinweis(st([2, 2, 71]), art);
    if (!x || x[0] !== "Schnee ab etwa 16 Uhr")
        return "Schnee: " + x;
    x = hinweis(st([0, 0, 3], [0, 60, 0]), art);
    if (!x || x[0] !== "Regen ab etwa 15 Uhr")
        return "Regenchance: " + x;
    x = hinweis(st([0, 0, 0, 0], null, [4, 2, -1, -3]), art);
    if (!x || x[0] !== "Frost ab etwa 16 Uhr" || x[2] !== "ac_unit")
        return "Frost: " + x;
    x = hinweis(st([0, 1, 2, 3, 0]), art);
    if (!x || x[0] !== "Trocken in den nächsten 4 Stunden")
        return "Trocken: " + x;
    if (hinweis([], art) !== null || hinweis(null, art) !== null)
        return "leer";
    // Wind, UV, Dauer, Bildrate
    if (windAus(0, true) !== "N" || windAus(90, true) !== "O" || windAus(90, false) !== "E" || windAus(225, true) !== "SW" || windAus(350, true) !== "N" || windAus(-45, true) !== "NW" || windAus(undefined, true) !== "")
        return "Windrichtung";
    if ([0, 2.9, 3, 5.9, 6, 8, 11].map(uvStufe).join() !== "0,0,1,1,2,3,4")
        return "UV-Stufen";
    if (dauer(460) !== "7 h 40 min" || dauer(120) !== "2 h" || dauer(5) !== "5 min" || dauer(0) !== "0 min")
        return "Dauer: " + [dauer(460), dauer(120), dauer(5), dauer(0)];
    if (bilder("aus", 20) !== 0 || bilder("ruhig", 20) !== 10 || bilder("ruhig", 8) !== 8 || bilder("voll", 20) !== 20 || bilder("voll", 99) !== 30 || bilder("voll", 1) !== 5 || bilder("voll", "x") !== 15)
        return "Bildrate";
    return "gut";
}
console.log(los());
