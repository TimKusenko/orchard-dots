.pragma library
// Rechnen mit Anmerkungen (Lagen in Anteilen 0…1 der Fläche). Gemeinsam für Vorschau und Bildschirmaufnahme.

// Umschließender Kasten [x, y, b, h]
function kasten(a) {
    if (!a || !a.art)
        return [0, 0, 0, 0];
    if (a.art === "linie" || a.art === "pfeil")
        return [Math.min(a.x1, a.x2), Math.min(a.y1, a.y2), Math.abs(a.x2 - a.x1), Math.abs(a.y2 - a.y1)];
    if (a.art === "stift") {
        let x0 = 1, y0 = 1, x1 = 0, y1 = 0;
        for (const z of a.zuege || [])
            for (const p of z) {
                x0 = Math.min(x0, p[0]);
                y0 = Math.min(y0, p[1]);
                x1 = Math.max(x1, p[0]);
                y1 = Math.max(y1, p[1]);
            }
        return x1 < x0 ? [0, 0, 0, 0] : [x0, y0, x1 - x0, y1 - y0];
    }
    if (a.art === "markierung") {
        let x0 = 1, y0 = 1, x1 = 0, y1 = 0;
        for (const r of a.rechtecke || []) {
            x0 = Math.min(x0, r[0]);
            y0 = Math.min(y0, r[1]);
            x1 = Math.max(x1, r[0] + r[2]);
            y1 = Math.max(y1, r[1] + r[3]);
        }
        return x1 < x0 ? [0, 0, 0, 0] : [x0, y0, x1 - x0, y1 - y0];
    }
    if (a.art === "notiz")
        return [a.x, a.y, a.b || 0.035, a.h || 0.027];
    return [a.x, a.y, a.b, a.h];
}

function kopie(a) {
    return JSON.parse(JSON.stringify(a));
}

// Um du/dv verschieben (Anteile)
function verschiebe(a, du, dv) {
    const n = kopie(a);
    if (n.art === "linie" || n.art === "pfeil") {
        n.x1 += du;
        n.x2 += du;
        n.y1 += dv;
        n.y2 += dv;
    } else if (n.art === "stift")
        n.zuege = n.zuege.map(z => z.map(p => [p[0] + du, p[1] + dv]));
    else if (n.art === "markierung")
        n.rechtecke = n.rechtecke.map(r => [r[0] + du, r[1] + dv, r[2], r[3]]);
    else {
        n.x += du;
        n.y += dv;
    }
    return n;
}

// Größe ändern: rechte untere Ecke auf (u, v); Unterschriften behalten ihr Seitenverhältnis.
function ziehe(a, u, v) {
    const n = kopie(a);
    if (n.art === "linie" || n.art === "pfeil") {
        n.x2 = u;
        n.y2 = v;
        return n;
    }
    if (n.x === undefined)
        return n;
    const b = Math.max(0.01, u - n.x), h = Math.max(0.01, v - n.y);
    if (n.art === "unterschrift" && n.b > 0)
        n.h = n.h * b / n.b, n.b = b;
    else
        n.b = b, n.h = h;
    return n;
}

function groessenbar(a) {
    return a && ["rechteck", "ellipse", "text", "unterschrift", "unkenntlich", "linie", "pfeil"].indexOf(a.art) >= 0;
}

// Liegt (u, v) auf der Anmerkung? toleranz in Anteilen
function trifft(a, u, v, tu, tv) {
    const k = kasten(a);
    return u >= k[0] - tu && u <= k[0] + k[2] + tu && v >= k[1] - tv && v <= k[1] + k[3] + tv;
}

// Rechteck aus zwei Punkten
function rechteck(u1, v1, u2, v2) {
    return [Math.min(u1, u2), Math.min(v1, v2), Math.abs(u2 - u1), Math.abs(v2 - v1)];
}

// Wörter zwischen zwei Punkten (Lesereihenfolge) für Auswahl und Markieren.
// woerter: [[text, x, y, b, h], …]
function naechstes(woerter, u, v) {
    let best = -1, d = 1e9;
    for (let i = 0; i < woerter.length; i++) {
        const w = woerter[i];
        const dx = u < w[1] ? w[1] - u : u > w[1] + w[3] ? u - w[1] - w[3] : 0;
        const dy = v < w[2] ? w[2] - v : v > w[2] + w[4] ? v - w[2] - w[4] : 0;
        const e = dx + dy * 3;
        if (e < d)
            d = e, best = i;
    }
    return best;
}

function zeilen(woerter, von, bis) {
    const r = [];
    for (let i = Math.min(von, bis); i <= Math.max(von, bis) && i >= 0; i++) {
        const w = woerter[i], l = r[r.length - 1];
        if (l && Math.abs(l[1] - w[2]) < w[4] * 0.5 && w[1] >= l[0] - 0.001) {
            const rechts = Math.max(l[0] + l[2], w[1] + w[3]), unten = Math.max(l[1] + l[3], w[2] + w[4]);
            l[1] = Math.min(l[1], w[2]);
            l[2] = rechts - l[0];
            l[3] = unten - l[1];
        } else
            r.push([w[1], w[2], w[3], w[4]]);
    }
    return r;
}

function text(woerter, von, bis) {
    const t = [];
    let zeile = null;
    for (let i = Math.min(von, bis); i <= Math.max(von, bis) && i >= 0; i++) {
        const w = woerter[i];
        if (zeile !== null && Math.abs(zeile - w[2]) > w[4] * 0.5)
            t.push("\n");
        else if (t.length)
            t.push(" ");
        t.push(w[0]);
        zeile = w[2];
    }
    return t.join("");
}
