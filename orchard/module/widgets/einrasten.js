.pragma library

// Einrasten beim Ablegen eines Widgets: Kanten der anderen Karten, bündig oder mit Lücke daneben.

// Mögliche Stellen für die linke (bzw. obere) Kante einer Karte der Größe groesse neben den anderen.
// andere: [{ von, groesse }] auf derselben Achse.
function ziele(andere, groesse, luecke) {
    const l = [];
    for (const a of andere)
        l.push(a.von, a.von + a.groesse + luecke, a.von - groesse - luecke, a.von + a.groesse - groesse);
    return l;
}

// Die nächste Stelle innerhalb von weite, sonst null.
function naechste(wert, stellen, weite) {
    let beste = null;
    for (const z of stellen)
        if (Math.abs(z - wert) <= weite && (beste === null || Math.abs(z - wert) < Math.abs(beste - wert)))
            beste = z;
    return beste;
}

// Größenfaktor je Karte; gilt nur auf dem Schreibtisch.
var faktoren = { klein: 0.8, mittel: 1, gross: 1.25 };

// Gezeichnete Größe einer Karte. Die eigenen Uhren (groß, Zeiger) haben ein eigenes Grundmaß.
function masse(id, uhrStil, groesse, kartenB, kartenH) {
    const f = faktoren[groesse] ?? 1;
    const eigen = id === "uhr" && (uhrStil === "gross" || uhrStil === "analog");
    const b = eigen ? (uhrStil === "gross" ? 400 : 210) : kartenB;
    const h = eigen ? (uhrStil === "gross" ? 176 : 210) : kartenH;
    return { grundB: b, grundH: h, b: Math.round(b * f), h: Math.round(h * f), faktor: f, eigen: eigen };
}

// Gespeichert sind x und y als Anteil der freien Fläche: passt dann auf jeden Bildschirm.
function lage(ax, ay, b, h, schirmB, schirmH, oben) {
    const frei = Math.max(1, schirmB - b - 20), freiH = Math.max(1, schirmH - h - oben - 10);
    const k = v => Math.max(0, Math.min(1, v));
    // Ganze Pixel: Schrift bleibt scharf.
    return { x: Math.round(10 + k(ax) * frei), y: Math.round(oben + k(ay) * freiH) };
}

// Ablegen an Pixelstelle x, y: erst an den Kanten der anderen einrasten (bündig oder mit Lücke), sonst aufs Raster.
// andere: [{ x, y, b, h }]. Ergebnis: Anteile wie in widgets.liste.
function ablegen(x, y, b, h, andere, schirmB, schirmH, oben, luecke, einrasten, raster) {
    // Die Bildschirmränder sind immer Ziele, die anderen Karten nur mit Einrasten.
    const zx = [10, schirmB - 10 - b].concat(einrasten ? ziele(andere.map(t => ({ von: t.x, groesse: t.b })), b, luecke) : []);
    const zy = [oben, schirmH - 10 - h].concat(einrasten ? ziele(andere.map(t => ({ von: t.y, groesse: t.h })), h, luecke) : []);
    const ex = naechste(x, zx, 16), ey = naechste(y, zy, 16);
    const gx = ex !== null ? ex - 10 : Math.round((x - 10) / raster) * raster;
    const gy = ey !== null ? ey - oben : Math.round((y - oben) / raster) * raster;
    // Nie auf eine andere Karte: dann an die nächste freie Stelle.
    const f = freiNahe(10 + gx, oben + gy, b, h, andere, schirmB, schirmH, oben, raster);
    return f ? anteil(f.x, f.y, b, h, schirmB, schirmH, oben) : anteil(10 + gx, oben + gy, b, h, schirmB, schirmH, oben);
}

// Pixelstelle → Anteile der freien Fläche (Gegenstück zu lage).
function anteil(x, y, b, h, schirmB, schirmH, oben) {
    const frei = Math.max(1, schirmB - b - 20), freiH = Math.max(1, schirmH - h - oben - 10);
    const r = v => Math.round(Math.max(0, Math.min(1, v)) * 10000) / 10000;
    return { x: r((x - 10) / frei), y: r((y - oben) / freiH) };
}

// Überdeckt die Karte (x, y, b, h) eine der anderen? Kanten dürfen sich berühren.
function ueberdeckt(x, y, b, h, andere) {
    return andere.some(t => x < t.x + t.b && t.x < x + b && y < t.y + t.h && t.y < y + h);
}

// Nächste freie Stelle (Pixel) zu x, y, damit Karten nie übereinander liegen und mindestens die Lücke (10 px)
// Abstand halten. Sucht auf dem Raster, an den Rändern und neben den anderen; null, wenn der Schirm voll ist.
function freiNahe(x, y, b, h, andere0, schirmB, schirmH, oben, raster) {
    const andere = andere0.map(t => ({ x: t.x - 9, y: t.y - 9, b: t.b + 18, h: t.h + 18, ox: t.x, oy: t.y, ob: t.b, oh: t.h }));
    const minX = 10, maxX = schirmB - 10 - b, minY = oben, maxY = schirmH - 10 - h;
    if (maxX < minX || maxY < minY)
        return null;
    const kx = Math.max(minX, Math.min(maxX, x)), ky = Math.max(minY, Math.min(maxY, y));
    if (!ueberdeckt(kx, ky, b, h, andere))
        return { x: kx, y: ky };
    const xs = [minX, maxX], ys = [minY, maxY];
    for (let v = minX; v <= maxX; v += raster)
        xs.push(v);
    for (let v = minY; v <= maxY; v += raster)
        ys.push(v);
    // Auch bündig neben den anderen.
    for (const t of andere) {
        xs.push(t.ox - b - 10, t.ox + t.ob + 10, t.ox);
        ys.push(t.oy - h - 10, t.oy + t.oh + 10, t.oy);
    }
    let beste = null, abstand = Infinity;
    for (const px of xs) {
        if (px < minX || px > maxX)
            continue;
        for (const py of ys) {
            if (py < minY || py > maxY)
                continue;
            const d = (px - kx) * (px - kx) + (py - ky) * (py - ky);
            if (d < abstand && !ueberdeckt(px, py, b, h, andere)) {
                beste = { x: px, y: py };
                abstand = d;
            }
        }
    }
    return beste;
}

// Alle Karten auf einen Bildschirm legen. Gespeicherte Anteile passen auf kleineren Schirmen nicht mehr
// nebeneinander: eine Karte, die auf einer früheren läge, rückt an die nächste freie Stelle, ohne Platz
// bleibt sie weg (null). karten: [{ ax, ay, b, h }] in Listenreihenfolge.
function anordnen(karten, schirmB, schirmH, oben, raster) {
    const fertig = [], aus = [];
    for (const k of karten) {
        const p = lage(k.ax, k.ay, k.b, k.h, schirmB, schirmH, oben);
        const o = ueberdeckt(p.x, p.y, k.b, k.h, fertig) ? freiNahe(p.x, p.y, k.b, k.h, fertig, schirmB, schirmH, oben, raster) : p;
        aus.push(o);
        if (o)
            fertig.push({ x: o.x, y: o.y, b: k.b, h: k.h });
    }
    return aus;
}
