.pragma library
// Reine Funktionen der Suche, ohne QML, damit sie sich einzeln testen lassen.

const _glatt = new Map(); // dieselben Namen kommen bei jedem Tastendruck wieder
function glatt(s) {
    s = String(s || "");
    let g = _glatt.get(s);
    if (g === undefined) {
        g = s.toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "").replace(/ß/g, "ss");
        if (_glatt.size > 4000)
            _glatt.clear();
        _glatt.set(s, g);
    }
    return g;
}
const _worte = new Map();
// Wörter mit ihrer Stelle im Text; „LibreOffice" zählt als zwei.
function worte(s) {
    s = String(s || "");
    let w = _worte.get(s);
    if (w === undefined) {
        w = [];
        const t = glatt(s), gleich = t.length === s.length;
        for (let i = 0; i < t.length; i++) {
            if (!/[a-z0-9]/.test(t[i]))
                continue;
            const neu = i === 0 || !/[a-z0-9]/.test(t[i - 1]) || gleich && /[A-ZÄÖÜ]/.test(s[i]) && /[a-zäöü]/.test(s[i - 1]);
            if (neu)
                w.push({ i: i, t: "" });
            w[w.length - 1].t += t[i];
        }
        if (_worte.size > 4000)
            _worte.clear();
        _worte.set(s, w);
    }
    return w;
}

// Vertippt? Abstand zwischen f und dem Anfang von w (fehlender, falscher, vertauschter Buchstabe), höchstens max.
function vertippt(w, f, max) {
    if (w[0] !== f[0] && w[1] !== f[0] && w[0] !== f[1])
        return max + 1;
    const n = Math.min(w.length, f.length + max);
    let vv = null, v = Array.from({ length: n + 1 }, (_, i) => i);
    for (let i = 1; i <= f.length; i++) {
        const z = [i];
        for (let j = 1; j <= n; j++) {
            z[j] = Math.min(v[j] + 1, z[j - 1] + 1, v[j - 1] + (f[i - 1] === w[j - 1] ? 0 : 1));
            if (i > 1 && j > 1 && f[i - 1] === w[j - 2] && f[i - 2] === w[j - 1])
                z[j] = Math.min(z[j], vv[j - 2] + 1);
        }
        if (Math.min(...z) > max)
            return max + 1;
        vv = v;
        v = z;
    }
    return Math.min(...v); // das Wort darf weitergehen
}

// 0 = kein Treffer. Ganzer Name, Anfang, Wortanfang, Anfangsbuchstaben („vsc"), Mitte, Tippfehler, verstreut.
function punkte(text, frage) {
    const t = glatt(text), f = glatt(frage).trim();
    if (f === "" || t === "")
        return 0;
    if (t === f)
        return 1000;
    const i = t.indexOf(f);
    if (i === 0)
        return 850 - Math.min(150, t.length);
    const w = worte(text);
    if (i > 0 && w.some(x => x.i === i))
        return 680 - Math.min(80, i);
    if (f.includes(" ")) {
        // Jedes getippte Wort muss passen, die Reihenfolge ist egal.
        let s = 0;
        const teile = f.split(/\s+/);
        for (const x of teile) {
            const p = punkte(text, x);
            if (p < 200)
                return 0;
            s += p;
        }
        return Math.min(640, s / teile.length);
    }
    if (f.length > 1 && w.length > 1) {
        const a = w.map(x => x.t[0]).join("");
        if (a.startsWith(f))
            return 620 - Math.min(60, 5 * (a.length - f.length));
    }
    if (i > 0 && f.length > 1)
        return 420 - Math.min(150, i);
    if (f.length >= 4) {
        const max = f.length >= 8 ? 2 : 1;
        let d = max + 1;
        for (const x of w)
            if (x.t.length >= f.length - max)
                d = Math.min(d, vertippt(x.t, f, max));
        if (d <= max)
            return 330 - 50 * d;
    }
    const o = f.length > 2 ? verstreut(t, f, w) : null;
    return o ? Math.max(1, 190 - (o[o.length - 1] - o[0] - f.length) * 12) : 0;
}

// Buchstaben in der richtigen Reihenfolge, ab einem Wortanfang und nicht zu weit verteilt („frfx").
function verstreut(t, f, w) {
    for (const x of w) {
        if (x.t[0] !== f[0])
            continue;
        const o = [x.i];
        for (let j = x.i + 1; j < t.length && o.length < f.length; j++)
            if (t[j] === f[o.length])
                o.push(j);
        if (o.length === f.length && o[o.length - 1] - o[0] < f.length * 2.5)
            return o;
    }
    return null;
}

function passt(text, frage) {
    return punkte(text, frage) >= 200;
}

function sauber(s) {
    return s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}
// Titel mit den getroffenen Buchstaben in fett, für Text.StyledText.
function fett(text, frage) {
    text = String(text || "");
    const t = glatt(text), f = glatt(frage).trim();
    if (f === "" || t.length !== text.length)
        return sauber(text);
    const an = new Set();
    const w = worte(text);
    for (const x of t.includes(f) ? [f] : f.split(/\s+/)) {
        let i = t.indexOf(x);
        const anfang = w.find(y => t.startsWith(x, y.i));
        if (anfang)
            i = anfang.i;
        if (i >= 0)
            for (let k = 0; k < x.length; k++)
                an.add(i + k);
        else if (w.length > 1 && w.map(y => y.t[0]).join("").startsWith(x))
            w.slice(0, x.length).forEach(y => an.add(y.i));
        else
            (x.length > 2 && verstreut(t, x, w) || []).forEach(k => an.add(k));
    }
    let aus = "";
    for (let i = 0; i < text.length; i++) {
        const a = an.has(i);
        if (a && !an.has(i - 1))
            aus += "<b>";
        aus += sauber(text[i]);
        if (a && !an.has(i + 1))
            aus += "</b>";
    }
    return aus;
}

// Wie gern jemand ein Programm benutzt: oft zählt, zuletzt zählt auch.
function beliebt(id, genutzt, zuletzt) {
    const i = (zuletzt || []).indexOf(id);
    return Math.min(60, (genutzt[id] || 0) * 4) + (i >= 0 ? Math.max(0, 24 - 3 * i) : 0);
}
function programmPunkte(p, frage) {
    const stichwort = (p.keywords || []).reduce((m, k) => Math.max(m, punkte(k, frage)), 0);
    return Math.max(punkte(p.name, frage), punkte(p.genericName, frage) * 0.7, stichwort >= 500 ? stichwort * 0.5 : 0, punkte(p.id, frage) >= 400 ? 250 : 0);
}
function programme(alle, frage, max, genutzt, zuletzt) {
    const oft = p => beliebt(p.id, genutzt, zuletzt);
    if (frage === "")
        return alle.slice().sort((a, b) => oft(b) - oft(a) || a.name.localeCompare(b.name)).slice(0, max);
    const l = [];
    for (const p of alle) {
        const s = programmPunkte(p, frage);
        if (s > 0)
            l.push({ p: p, s: s + oft(p) });
    }
    return l.sort((a, b) => b.s - a.s || a.p.name.localeCompare(b.p.name)).slice(0, max).map(x => x.p);
}

// Rechnet + - * / ^ % und Klammern aus. Eigener Leser statt eval. null = keine Rechnung.
function rechne(roh) {
    let s = roh.toLowerCase().replace(/(\d)\s*x\s*(?=\d)/g, "$1*").replace(/%\s*(von|of)\s*/g, "%*").replace(/\s+/g, "").replace(/[×·]/g, "*").replace(/[÷:]/g, "/").replace(/−/g, "-").replace(/=$/, "");
    s = s.replace(/wurzel|sqrt|√/g, "w").replace(/pi|π/g, "p");
    if (!/[0-9p]/.test(s) || !/[-+*\/^%(w]/.test(s) || /[^0-9.,+\-*\/^%()wp]/.test(s))
        return null;
    // „1.234,5" und „1,234.5": stehen beide da, trennt das erste die Tausender.
    s = s.replace(/[\d.,]+/g, z => {
        const p = z.indexOf("."), k = z.indexOf(",");
        return p >= 0 && k >= 0 ? z.split(p < k ? "." : ",").join("").replace(",", ".") : z.replace(",", ".");
    });
    let prozent = false; // „100 + 10 %" meint zehn Prozent von hundert
    let i = 0;
    const ende = {};
    function zahl() {
        const m = /^(\d+\.?\d*|\.\d+)/.exec(s.slice(i));
        if (!m)
            throw ende;
        i += m[0].length;
        return parseFloat(m[0]);
    }
    function atom() {
        if (s[i] === "-") {
            i++;
            return -potenz();
        }
        if (s[i] === "+") {
            i++;
            return potenz();
        }
        let v;
        if (s[i] === "(") {
            i++;
            v = summe();
            if (s[i] !== ")")
                throw ende;
            i++;
        } else if (s[i] === "w") {
            i++;
            v = Math.sqrt(atom());
        } else if (s[i] === "p") {
            i++;
            v = Math.PI;
        } else
            v = zahl();
        prozent = false;
        while (s[i] === "%") {
            i++;
            v /= 100;
            prozent = true;
        }
        return v;
    }
    function potenz() {
        const b = atom();
        if (s[i] === "^") {
            i++;
            return Math.pow(b, potenz());
        }
        return b;
    }
    function produkt() {
        let v = potenz();
        while (s[i] === "*" || s[i] === "/") {
            const o = s[i++];
            const w = potenz();
            v = o === "*" ? v * w : v / w;
            prozent = false;
        }
        return v;
    }
    function summe() {
        let v = produkt();
        while (s[i] === "+" || s[i] === "-") {
            const o = s[i++];
            let w = produkt();
            if (prozent)
                w *= v;
            prozent = false;
            v = o === "+" ? v + w : v - w;
        }
        return v;
    }
    try {
        const v = summe();
        return i === s.length && isFinite(v) && !/^[-+]?[\d.]+$/.test(s) ? v : null;
    } catch (e) {
        if (e === ende)
            return null;
        throw e;
    }
}

function stellen(v) {
    const t = String(parseFloat(v.toPrecision(12)));
    return t.includes("e") || !t.includes(".") ? 0 : Math.min(10, t.split(".")[1].length);
}

// Höchstes s zuerst, Gleiche in ihrer Reihenfolge (das eingebaute sort würfelt sie durcheinander).
function ordne(liste) {
    return liste.map((x, i) => ({ x: x, i: i })).sort((a, b) => b.x.s - a.x.s || a.i - b.i).map(y => y.x);
}

// Zeilen: „😀 lachend smile grinsen"
function liesEmojis(text) {
    return text.split("\n").filter(z => z !== "" && z[0] !== "#").map(z => {
        const i = z.indexOf(" ");
        return { z: z.slice(0, i), n: z.slice(i + 1) };
    });
}
function emojis(alle, frage, max) {
    const f = frage.trim();
    if (f === "")
        return alle.slice(0, max);
    return ordne(alle.map(e => ({ e: e, s: punkte(e.n, f) })).filter(x => x.s >= 200)).slice(0, max).map(x => x.e);
}
