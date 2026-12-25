.pragma library

// Lebendiger Wetterhimmel (WetterHimmel.qml): Tageszeit, Himmelsfarben, Stärke von Wolken, Regen, Schnee, Nebel,
// Sternen und Sonne – reine Rechnung ohne Qt, damit sie sich ohne Oberfläche prüfen lässt (tests/wetter_test.sh).
// Farben sind [r, g, b] von 0 bis 1.

// "07:45" → 465, sonst -1
function minuten(t) {
    const m = /^(\d{1,2}):(\d{2})$/.exec(String(t || ""));
    return m && +m[1] < 24 && +m[2] < 60 ? +m[1] * 60 + +m[2] : -1;
}

// Minuten seit Mitternacht am Wetter-Ort. versatz = Abstand zu UTC in Sekunden (open-meteo „utc_offset_seconds");
// fehlt er, gilt die Uhr dieses Rechners.
function ortMinuten(jetztMs, versatz) {
    if (typeof versatz === "number" && isFinite(versatz)) {
        const m = Math.floor((jetztMs / 60000 + versatz / 60) % 1440);
        return m < 0 ? m + 1440 : m;
    }
    const d = new Date(jetztMs);
    return d.getHours() * 60 + d.getMinutes();
}

function _klemm(x) {
    return Math.max(0, Math.min(1, x));
}
function _stufe(a, b, x) {
    const t = _klemm((x - a) / (b - a));
    return t * t * (3 - 2 * t);
}
function _misch(a, b, t) {
    return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t];
}

// Stand der Sonne: tag 0…1 (weich über die Dämmerung), glut 0…1 (Morgen-/Abendrot rund um Auf- und Untergang),
// morgen (vor Mittag), anteil 0…1 (Weg der Sonne über den Tag, außerhalb begrenzt).
function lage(n, auf, unter) {
    const a = auf >= 0 && unter > auf ? auf : 7 * 60;
    const u = auf >= 0 && unter > auf ? unter : 19 * 60;
    const tag = _stufe(a - 30, a + 30, n) * (1 - _stufe(u - 30, u + 30, n));
    const glut = Math.max(0, 1 - Math.abs(n - a) / 55, 1 - Math.abs(n - u) / 55);
    return { tag: tag, glut: glut, morgen: n < (a + u) / 2, anteil: _klemm((n - a) / (u - a)), auf: a, unter: u };
}

// Wie stark es je Wetterlage regnet, schneit … (WMO-Code genauer als die Symbolart).
function staerken(art, code) {
    const s = { wolken: 0, grau: 0, regen: 0, schnee: 0, nebel: 0, sonne: 1, sterne: 1, blitz: false, sturm: false };
    if (art === "teils") {
        s.wolken = code === 1 ? 0.3 : 0.5;
        s.grau = 0.2;
        s.sonne = 0.75;
        s.sterne = 0.6;
    } else if (art === "wolke") {
        s.wolken = 0.85;
        s.grau = 0.8;
        s.sonne = 0;
        s.sterne = 0.08;
    } else if (art === "nebel") {
        s.wolken = 0.35;
        s.grau = 0.9;
        s.nebel = 1;
        s.sonne = 0;
        s.sterne = 0;
    } else if (art === "niesel") {
        s.wolken = 0.8;
        s.grau = 0.85;
        s.regen = code >= 55 ? 0.45 : 0.3;
        s.sonne = s.sterne = 0;
    } else if (art === "regen") {
        s.wolken = 0.9;
        s.grau = 0.9;
        s.regen = code === 65 || code === 67 || code === 82 ? 1 : code === 63 || code === 81 ? 0.75 : 0.5;
        s.sonne = s.sterne = 0;
    } else if (art === "schnee") {
        s.wolken = 0.75;
        s.grau = 0.7;
        s.schnee = code === 75 || code === 86 ? 1 : code === 73 ? 0.75 : 0.5;
        s.sonne = s.sterne = 0;
    } else if (art === "gewitter") {
        s.wolken = 1;
        s.grau = 1;
        s.regen = 0.85;
        s.sonne = s.sterne = 0;
        s.blitz = true;
        s.sturm = true;
    } else if (art !== "klar") {
        s.sonne = 0;
    } else {
        s.wolken = 0.04;
    }
    return s;
}

// Grundfarben (dunkle Oberfläche); hell wird alles zur Mitte hin aufgehellt, damit dunkle Schrift lesbar bleibt.
const TAG = [[0.13, 0.36, 0.74], [0.3, 0.55, 0.84]];
const TAG_GRAU = [[0.3, 0.35, 0.43], [0.45, 0.5, 0.57]];
const STURM = [[0.13, 0.14, 0.2], [0.27, 0.29, 0.35]];
const NACHT = [[0.03, 0.05, 0.14], [0.1, 0.15, 0.31]];
const NACHT_GRAU = [[0.08, 0.09, 0.12], [0.17, 0.18, 0.22]];
const MORGEN = [[0.3, 0.33, 0.6], [0.93, 0.58, 0.42]];
const ABEND = [[0.22, 0.22, 0.5], [0.9, 0.44, 0.3]];

// Alles, was der Himmel braucht: { oben, unten, wolkeFarbe, wolken, regen, schnee, nebel, sterne, sonne, blitz }
function himmel(art, code, l, dunkel) {
    const s = staerken(art, code);
    const tagF = s.sturm ? STURM : [_misch(TAG[0], TAG_GRAU[0], s.grau), _misch(TAG[1], TAG_GRAU[1], s.grau)];
    const nachtF = [_misch(NACHT[0], NACHT_GRAU[0], s.grau), _misch(NACHT[1], NACHT_GRAU[1], s.grau)];
    let oben = _misch(nachtF[0], tagF[0], l.tag);
    let unten = _misch(nachtF[1], tagF[1], l.tag);
    // Morgen- und Abendrot – hinter dichten Wolken nur schwach.
    const glut = l.glut * (1 - 0.75 * s.grau);
    const g = l.morgen ? MORGEN : ABEND;
    oben = _misch(oben, g[0], glut * 0.7);
    unten = _misch(unten, g[1], glut * 0.85);
    // Wolken: am Tag hell, nachts grau-blau, im Abendrot leicht getönt, bei Regen schwerer.
    let wolke = _misch([0.3, 0.33, 0.4], [0.86, 0.88, 0.93], l.tag);
    const nass = s.regen > 0 || s.sturm;
    wolke = _misch(wolke, nass ? _misch([0.2, 0.22, 0.27], [0.44, 0.47, 0.54], l.tag) : _misch(wolke, [0.55, 0.58, 0.64], 0.6), s.grau * (nass ? 0.8 : 0.5));
    wolke = _misch(wolke, g[1], glut * 0.35);
    if (!dunkel) {
        oben = _misch(oben, [1, 1, 1], 0.42);
        unten = _misch(unten, [1, 1, 1], 0.55);
        wolke = _misch(wolke, [1, 1, 1], 0.35);
    }
    return {
        oben: oben,
        unten: unten,
        wolkeFarbe: wolke,
        wolken: s.wolken,
        regen: s.regen,
        schnee: s.schnee,
        nebel: s.nebel,
        sterne: s.sterne * (1 - l.tag) * (dunkel ? 1 : 0.55),
        sonne: s.sonne * l.tag,
        blitz: s.blitz
    };
}

// Kurzer Hinweis für die nächsten Stunden: [deutsch, englisch, Symbol] oder null.
// stunden: [{ uhr: "15", code, regen, genau }], Eintrag 0 = jetzt; art = Funktion aus wetterart.js.
function hinweis(stunden, art) {
    if (!stunden || stunden.length < 2)
        return null;
    const nass = s => {
        const a = art(s.code);
        return a === "regen" || a === "niesel" || a === "gewitter" || a === "schnee";
    };
    const wort = a => a === "gewitter" ? ["Gewitter", "Thunderstorms", "thunderstorm"] : a === "schnee" ? ["Schnee", "Snow", "weather_snowy"] : ["Regen", "Rain", "rainy"];
    const uhr = s => [s.uhr + " Uhr", s.uhr + ":00"];
    if (nass(stunden[0])) {
        const w = wort(art(stunden[0].code));
        const ende = stunden.findIndex((s, i) => i > 0 && !nass(s) && s.regen < 40);
        if (ende < 0)
            return [w[0] + " hält an", w[1] + " continues", w[2]];
        return [w[0] + " hört gegen " + uhr(stunden[ende])[0] + " auf", w[1] + " ends around " + uhr(stunden[ende])[1], w[2]];
    }
    // Gewitter vor Regen: wenn beides kommt, ist das Gewitter wichtiger.
    const gewitter = stunden.findIndex((s, i) => i > 0 && art(s.code) === "gewitter");
    const nassAb = gewitter > 0 ? gewitter : stunden.findIndex((s, i) => i > 0 && (nass(s) || s.regen >= 55));
    if (nassAb > 0) {
        const w = wort(art(stunden[nassAb].code) === "schnee" ? "schnee" : gewitter > 0 ? "gewitter" : "regen");
        return [w[0] + " ab etwa " + uhr(stunden[nassAb])[0], w[1] + " likely from " + uhr(stunden[nassAb])[1], w[2]];
    }
    if (stunden[0].genau > 0.5) {
        const frost = stunden.findIndex((s, i) => i > 0 && i <= 16 && s.genau < 0);
        if (frost > 0)
            return ["Frost ab etwa " + uhr(stunden[frost])[0], "Frost from about " + uhr(stunden[frost])[1], "ac_unit"];
    }
    return ["Trocken in den nächsten " + (stunden.length - 1) + " Stunden", "Dry for the next " + (stunden.length - 1) + " hours", "umbrella"];
}

// Woher der Wind kommt (Grad, 0 = Norden) → Kürzel
function windAus(grad, deutsch) {
    if (typeof grad !== "number" || !isFinite(grad))
        return "";
    const i = Math.round((((grad % 360) + 360) % 360) / 45) % 8;
    return (deutsch ? ["N", "NO", "O", "SO", "S", "SW", "W", "NW"] : ["N", "NE", "E", "SE", "S", "SW", "W", "NW"])[i];
}

// UV-Index → Stufe 0 (niedrig) … 4 (extrem), wie üblich eingeteilt
function uvStufe(uv) {
    return uv < 3 ? 0 : uv < 6 ? 1 : uv < 8 ? 2 : uv < 11 ? 3 : 4;
}

// Dauer in Minuten → "7 h 40 min"
function dauer(m) {
    const h = Math.floor(m / 60), r = Math.round(m % 60);
    return (h > 0 ? h + " h" : "") + (h > 0 && r > 0 ? " " : "") + (r > 0 || h === 0 ? r + " min" : "");
}

// Bildrate je Stufe: ruhig höchstens 10, voll wie eingestellt (5…30, Vorgabe 15).
// Jedes Bild zeichnet das ganze Fenster neu – darum bewusst niedrig.
function bilder(stufe, eingestellt) {
    const f = Math.max(5, Math.min(30, Number(eingestellt) || 15));
    return stufe === "aus" ? 0 : stufe === "ruhig" ? Math.min(10, f) : f;
}
