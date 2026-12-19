.pragma library
// Reine Funktionen der Suche, ohne QML, damit sie sich einzeln testen lassen.

function glatt(s) {
    return String(s || "").toLowerCase().normalize("NFD").replace(/[\u0300-\u036f]/g, "");
}

// 0 = kein Treffer. Anfang des Namens vor Wortanfang vor Mitte vor verstreuten Buchstaben.
function punkte(text, frage) {
    const t = glatt(text), f = glatt(frage);
    if (f === "" || t === "")
        return 0;
    if (t === f)
        return 1000;
    const i = t.indexOf(f);
    if (i === 0)
        return 800 - Math.min(200, t.length);
    if (i > 0)
        return (/[^a-z0-9]/.test(t[i - 1]) ? 600 : 400) - Math.min(200, i);
    let k = 0, spruenge = 0, letzte = -1;
    for (let j = 0; j < t.length && k < f.length; j++) {
        if (t[j] === f[k]) {
            if (letzte >= 0)
                spruenge += j - letzte - 1;
            letzte = j;
            k++;
        }
    }
    return k === f.length && f.length > 1 ? Math.max(1, 150 - spruenge * 6) : 0;
}

function passt(text, frage) {
    return punkte(text, frage) >= 200;
}

function programme(alle, frage, max, genutzt) {
    const oft = p => Math.min(60, (genutzt[p.id] || 0) * 4);
    if (frage === "")
        return alle.slice().sort((a, b) => oft(b) - oft(a) || a.name.localeCompare(b.name)).slice(0, max);
    const l = [];
    for (const p of alle) {
        const s = Math.max(punkte(p.name, frage), punkte(p.genericName, frage) * 0.7, punkte((p.keywords || []).join(" "), frage) * 0.5, passt(p.id, frage) ? 250 : 0);
        if (s > 0)
            l.push({ p: p, s: s + oft(p) });
    }
    return l.sort((a, b) => b.s - a.s || a.p.name.localeCompare(b.p.name)).slice(0, max).map(x => x.p);
}

// Rechnet + - * / ^ % und Klammern aus. Eigener Leser statt eval. null = keine Rechnung.
function rechne(roh) {
    let s = roh.replace(/\s+/g, "").replace(/×/g, "*").replace(/[÷:]/g, "/").replace(/=$/, "");
    if (!/[0-9]/.test(s) || !/[-+*\/^%(]/.test(s) || /[^0-9.,+\-*\/^%()]/.test(s))
        return null;
    s = s.replace(/,/g, ".");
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
        } else
            v = zahl();
        while (s[i] === "%") {
            i++;
            v /= 100;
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
        }
        return v;
    }
    function summe() {
        let v = produkt();
        while (s[i] === "+" || s[i] === "-") {
            const o = s[i++];
            const w = produkt();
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
    return alle.map(e => ({ e: e, s: punkte(e.n, f) })).filter(x => x.s >= 200).sort((a, b) => b.s - a.s).slice(0, max).map(x => x.e);
}
