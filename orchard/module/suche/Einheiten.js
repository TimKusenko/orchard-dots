.pragma library
// Einheiten umrechnen, ganz ohne Netz. Währungen fehlen mit Absicht: Kurse gibt es nur online.

// Je Art: [Anzeige, Faktor zur Grundeinheit, weitere Schreibweisen …]
const ARTEN = [
    [["mm", 0.001, "millimeter"], ["cm", 0.01, "zentimeter", "centimeter", "centimetre"], ["m", 1, "meter", "metre"], ["km", 1000, "kilometer", "kilometre"], ["Zoll", 0.0254, "in", "inch", "inches", "\""], ["Fuß", 0.3048, "fuss", "ft", "foot", "feet"], ["Yard", 0.9144, "yd", "yards"], ["Meilen", 1609.344, "meile", "mi", "mile", "miles"], ["Seemeilen", 1852, "seemeile", "sm", "nmi"], ["Lichtjahre", 9.4607304725808e15, "lichtjahr", "ly"]],
    [["mg", 1e-6, "milligramm"], ["g", 0.001, "gramm", "gram", "grams"], ["kg", 1, "kilo", "kilogramm", "kilogram"], ["t", 1000, "tonne", "tonnen", "ton"], ["lb", 0.45359237, "lbs", "pound", "pounds"], ["Pfund (500 g)", 0.5, "pfund"], ["oz", 0.028349523125, "unze", "unzen", "ounce", "ounces"]],
    [["ml", 0.001, "milliliter"], ["cl", 0.01, "zentiliter"], ["dl", 0.1, "deziliter"], ["l", 1, "liter", "litre", "liters"], ["m³", 1000, "m3", "kubikmeter"], ["Gallonen (US)", 3.785411784, "gal", "gallone", "gallonen", "gallon", "gallons"], ["Tassen (US)", 0.2365882365, "tasse", "tassen", "cup", "cups"], ["EL", 0.015, "esslöffel", "tbsp"], ["TL", 0.005, "teelöffel", "tsp"]],
    [["cm²", 0.0001, "cm2"], ["m²", 1, "m2", "qm", "quadratmeter"], ["Ar", 100], ["ha", 10000, "hektar"], ["km²", 1e6, "km2", "quadratkilometer"], ["Acre", 4046.8564224, "acres"]],
    [["km/h", 1, "kmh", "kph"], ["m/s", 3.6, "ms⁻¹"], ["mph", 1.609344], ["Knoten", 1.852, "kn", "kt", "knot", "knots"]],
    [["kB", 1e3, "kb"], ["MB", 1e6, "mb"], ["GB", 1e9, "gb"], ["TB", 1e12, "tb"], ["KiB", 1024, "kib"], ["MiB", 1048576, "mib"], ["GiB", 1073741824, "gib"], ["TiB", 1099511627776, "tib"], ["Byte", 1, "bytes"], ["Mbit", 125000, "mbit", "megabit"], ["Gbit", 125000000, "gbit", "gigabit"]],
    [["ms", 0.001, "millisekunden"], ["s", 1, "sek", "sekunde", "sekunden", "sec", "seconds"], ["min", 60, "minute", "minuten", "minutes"], ["h", 3600, "std", "stunde", "stunden", "hour", "hours"], ["Tage", 86400, "tag", "day", "days"], ["Wochen", 604800, "woche", "week", "weeks"], ["Jahre", 31557600, "jahr", "year", "years"]],
    [["J", 1, "joule"], ["kJ", 1000, "kilojoule"], ["kcal", 4184, "kalorien", "calories"], ["Wh", 3600], ["kWh", 3.6e6]],
    [["W", 1, "watt"], ["kW", 1000, "kilowatt"], ["PS", 735.49875], ["hp", 745.6998715822702]],
    [["hPa", 100, "mbar"], ["bar", 100000], ["psi", 6894.757293168], ["atm", 101325], ["Pa", 1, "pascal"]],
    [["°", 1, "grad", "deg"], ["rad", 57.29577951308232, "radiant"]]
];
const ENGLISCH = { "Zoll": "inches", "Fuß": "feet", "Yard": "yards", "Meilen": "miles", "Seemeilen": "nautical miles", "Lichtjahre": "light years", "Pfund (500 g)": "metric pounds", "Gallonen (US)": "gallons (US)", "Tassen (US)": "cups (US)", "EL": "tbsp", "TL": "tsp", "Ar": "ares", "Acre": "acres", "Knoten": "knots", "Byte": "bytes", "Tage": "days", "Wochen": "weeks", "Jahre": "years", "PS": "PS (metric hp)" };
function name(einheit, deutsch) {
    return deutsch ? einheit : ENGLISCH[einheit] || einheit;
}
const GRAD = [["°C", "c", "celsius"], ["°F", "f", "fahrenheit"], ["K", "k", "kelvin"]];

function _finde(wort, art) {
    const w = wort.toLowerCase().replace("^2", "²").replace("^3", "³");
    for (const a of art ? [art] : ARTEN)
        for (const e of a)
            if (e[0].toLowerCase() === w || e.indexOf(w, 2) >= 0)
                return { art: a, e: e };
    return null;
}
function _grad(wort) {
    const w = wort.toLowerCase().replace(/^°\s*/, "").replace(/^grad\s*/, "");
    return GRAD.findIndex(g => g.indexOf(w) > 0);
}
function _zahl(z) {
    const p = z.lastIndexOf("."), k = z.lastIndexOf(",");
    return parseFloat(p >= 0 && k >= 0 ? z.split(p < k ? "." : ",").join("").replace(",", ".") : z.replace(",", "."));
}

// „5 km in meilen", „20 °C in F", „3 zoll" → { wert, einheit, menge, von, alle: [[wert, einheit], …] } oder null
function rechneUm(text) {
    const m = /^\s*(-?\d[\d.,]*|-?[.,]\d+)\s*([°a-zäöüß²³⁻¹"\/^][°a-zäöüß²³⁻¹"\/^23 ]*?)(?:\s*(?:=|->|→|\s(?:in|nach|to|zu|als|as)\s)\s*([°a-zäöüß²³"\/^][°a-zäöüß²³"\/^23 ]*))?\s*=?\s*$/i.exec(text);
    if (!m)
        return null;
    const zahl = _zahl(m[1]);
    if (!isFinite(zahl))
        return null;
    // „20 Grad" meint die Temperatur, außer es geht ausdrücklich um Winkel.
    const g = /^(°|grad|deg)$/i.test(m[2]) && !/^rad/i.test(m[3] ?? "") ? 0 : _grad(m[2]);
    if (g >= 0 && (/[°]|grad|deg|ius|heit|vin/i.test(m[2]) || m[3])) {
        const c = g === 0 ? zahl : g === 1 ? (zahl - 32) / 1.8 : zahl - 273.15;
        const alle = [[c, "°C"], [c * 1.8 + 32, "°F"], [c + 273.15, "K"]];
        const z = m[3] ? _grad(m[3]) : g === 0 ? 1 : 0;
        return z < 0 || c < -273.15 ? null : { wert: alle[z][0], einheit: alle[z][1], menge: zahl, von: GRAD[g][0], alle: alle.filter((_, i) => i !== g && i !== z) };
    }
    const v = _finde(m[2]);
    if (!v || m[2].toLowerCase() === "in" && !m[3]) // „3 in" ist meist ein angefangener Satz
        return null;
    const basis = zahl * v.e[1];
    const alle = v.art.filter(e => e !== v.e).map(e => [basis / e[1], e[0]]);
    let z = null;
    if (m[3]) {
        z = _finde(m[3], v.art);
        if (!z)
            return null;
        z = [basis / z.e[1], z.e[0]];
    } else
        // Ohne Ziel: die Einheit, in der die Zahl am handlichsten wird.
        z = alle.slice().sort((a, b) => _sperrig(a[0]) - _sperrig(b[0]))[0];
    // Nur Größenordnungen, mit denen man etwas anfangen kann.
    return { wert: z[0], einheit: z[1], menge: zahl, von: v.e[0], alle: alle.filter(e => e[1] !== z[1] && (e[0] === 0 || Math.abs(e[0]) >= 0.001 && Math.abs(e[0]) < 1e9)).sort((a, b) => _sperrig(a[0]) - _sperrig(b[0])) };
}
function _sperrig(v) {
    return v === 0 ? 0 : Math.abs(Math.log10(Math.abs(v)) - 1);
}
