.pragma library
// Filter der Kamera als Farbmatrix (Zeilen R, G, B; Spalte 4 = Versatz). Ohne QML, damit Tests es prüfen können.
const L = [0.2126, 0.7152, 0.0722];

function einheit() {
    return [[1, 0, 0, 0], [0, 1, 0, 0], [0, 0, 1, 0]];
}
function mal(a, b) { // 3×4 mal 3×4 (als 4×4 mit Zeile 0 0 0 1)
    const r = [];
    for (let i = 0; i < 3; i++) {
        r.push([]);
        for (let j = 0; j < 4; j++) {
            let s = j === 3 ? a[i][3] : 0;
            for (let k = 0; k < 3; k++)
                s += a[i][k] * b[k][j];
            r[i].push(s);
        }
    }
    return r;
}
function saettigung(s) {
    return [0, 1, 2].map(i => [0, 1, 2].map(j => (1 - s) * L[j] + (i === j ? s : 0)).concat([0]));
}
function kontrast(c, heben) {
    const o = 0.5 * (1 - c) + (heben || 0);
    return [[c, 0, 0, o], [0, c, 0, o], [0, 0, c, o]];
}
function toenung(r, g, b) {
    return [[r, 0, 0, 0], [0, g, 0, 0], [0, 0, b, 0]];
}

// id, Name, Matrix, Vignette
const liste = [
    { id: "keiner", de: "Original", en: "Original", m: einheit(), v: 0 },
    { id: "lebhaft", de: "Lebhaft", en: "Vivid", m: mal(kontrast(1.08), saettigung(1.45)), v: 0 },
    { id: "warm", de: "Warm", en: "Warm", m: mal(toenung(1.08, 1.0, 0.86), saettigung(1.1)), v: 0.15 },
    { id: "kuehl", de: "Kühl", en: "Cool", m: mal(toenung(0.9, 1.0, 1.12), saettigung(0.95)), v: 0.1 },
    { id: "drama", de: "Drama", en: "Drama", m: mal(kontrast(1.35), saettigung(0.75)), v: 0.45 },
    { id: "verblasst", de: "Verblasst", en: "Faded", m: mal(kontrast(0.78, 0.06), saettigung(0.7)), v: 0.1 },
    { id: "sw", de: "Schwarzweiß", en: "Mono", m: mal(kontrast(1.12), saettigung(0)), v: 0.2 },
    { id: "sepia", de: "Sepia", en: "Sepia", m: mal([[0.393, 0.769, 0.189, 0], [0.349, 0.686, 0.168, 0], [0.272, 0.534, 0.131, 0]], kontrast(1.05)), v: 0.3 }
];

function finde(id) {
    return liste.find(f => f.id === id) ?? liste[0];
}
// Als Werte für Qt.matrix4x4 (Zeile für Zeile, 16 Zahlen)
function werte(id) {
    const m = finde(id).m;
    return m[0].concat(m[1], m[2], [0, 0, 0, 1]);
}
