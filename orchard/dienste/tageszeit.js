.pragma library

// Modus „automatisch": hell zwischen Sonnenauf- und -untergang am Wetter-Ort, ohne Wetterdaten 7–19 Uhr.

function minuten(t) {
    const m = /^(\d{1,2}):(\d{2})$/.exec(String(t || ""));
    return m && +m[1] < 24 && +m[2] < 60 ? +m[1] * 60 + +m[2] : -1;
}

// Sonnenzeiten aus wetter.json (open-meteo), solange sie höchstens eine Woche alt sind.
function sonne(roh, jetztMs) {
    if (!roh || typeof roh.zeit !== "number" || jetztMs - roh.zeit > 7 * 86400000 || roh.zeit - jetztMs > 86400000)
        return null;
    const a = minuten(roh.auf), u = minuten(roh.unter);
    return a >= 0 && u > a ? [a, u] : null;
}

function dunkel(jetzt, s) {
    const g = s || [7 * 60, 19 * 60];
    const n = jetzt.getHours() * 60 + jetzt.getMinutes();
    return n < g[0] || n >= g[1];
}
