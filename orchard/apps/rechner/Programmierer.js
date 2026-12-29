.pragma library
// Programmierer-Rechnen: ganze Zahlen mit fester Breite (8, 16, 32, 64 Bit), wahlweise mit Vorzeichen
// (Zweierkomplement). JavaScript-Zahlen sind nur bis 2⁵³ genau, darum liegt ein Wert hier als vier
// 16-Bit-Stücke vor: [l0, l1, l2, l3], das niedrigste zuerst. Eigener Leser, kein eval.
// Vorrang wie in C: | < ^ < & < << >> < + - < * / % < ~ und Minus davor.

const NULL = [0, 0, 0, 0];

function kopie(a) {
    return [a[0], a[1], a[2], a[3]];
}
function istNull(a) {
    return (a[0] | a[1] | a[2] | a[3]) === 0;
}
// Alles oberhalb der Breite weg.
function maske(a, breite) {
    const r = kopie(a);
    for (let i = 0; i < 4; i++) {
        const unten = i * 16;
        if (unten >= breite)
            r[i] = 0;
        else if (unten + 16 > breite)
            r[i] &= (1 << (breite - unten)) - 1;
    }
    return r;
}
function bit(a, i) {
    return (a[i >> 4] >> (i & 15)) & 1;
}
function kippe(a, i) {
    const r = kopie(a);
    r[i >> 4] ^= 1 << (i & 15);
    return r;
}
function aus(n) {
    // kleine ganze Zahl (|n| < 2⁵³) → Stücke, negativ als Zweierkomplement
    let m = Math.abs(Math.trunc(n));
    const r = [0, 0, 0, 0];
    for (let i = 0; i < 4 && m > 0; i++) {
        r[i] = m % 65536;
        m = Math.floor(m / 65536);
    }
    return n < 0 ? minus(r) : r;
}
function plus(a, b) {
    const r = [0, 0, 0, 0];
    let u = 0;
    for (let i = 0; i < 4; i++) {
        const s = a[i] + b[i] + u;
        r[i] = s & 0xffff;
        u = s >> 16;
    }
    return r;
}
function nicht(a) {
    return [~a[0] & 0xffff, ~a[1] & 0xffff, ~a[2] & 0xffff, ~a[3] & 0xffff];
}
function minus(a) {
    return plus(nicht(a), [1, 0, 0, 0]);
}
function weniger(a, b) {
    return plus(a, minus(b));
}
function mal(a, b) {
    const r = [0, 0, 0, 0];
    for (let i = 0; i < 4; i++) {
        let u = 0;
        for (let j = 0; i + j < 4; j++) {
            const s = r[i + j] + a[i] * b[j] + u; // < 2³³, genau
            r[i + j] = s % 65536;
            u = Math.floor(s / 65536);
        }
    }
    return r;
}
function und(a, b) {
    return [a[0] & b[0], a[1] & b[1], a[2] & b[2], a[3] & b[3]];
}
function oder(a, b) {
    return [a[0] | b[0], a[1] | b[1], a[2] | b[2], a[3] | b[3]];
}
function entweder(a, b) {
    return [a[0] ^ b[0], a[1] ^ b[1], a[2] ^ b[2], a[3] ^ b[3]];
}
function links1(a) {
    return [(a[0] << 1) & 0xffff, ((a[1] << 1) | (a[0] >> 15)) & 0xffff, ((a[2] << 1) | (a[1] >> 15)) & 0xffff, ((a[3] << 1) | (a[2] >> 15)) & 0xffff];
}
function rechts1(a, oben) {
    return [((a[0] >> 1) | (a[1] << 15)) & 0xffff, ((a[1] >> 1) | (a[2] << 15)) & 0xffff, ((a[2] >> 1) | (a[3] << 15)) & 0xffff, ((a[3] >> 1) | (oben << 15)) & 0xffff];
}
function vergleich(a, b) {
    for (let i = 3; i >= 0; i--)
        if (a[i] !== b[i])
            return a[i] < b[i] ? -1 : 1;
    return 0;
}
// Ohne Vorzeichen teilen: { q, r }
function teile(a, b) {
    let q = [0, 0, 0, 0], r = [0, 0, 0, 0];
    for (let i = 63; i >= 0; i--) {
        r = links1(r);
        r[0] |= bit(a, i);
        if (vergleich(r, b) >= 0) {
            r = weniger(r, b);
            q[i >> 4] |= 1 << (i & 15);
        }
    }
    return { q: q, r: r };
}
// Negativ in dieser Breite (oberstes Bit gesetzt)?
function negativ(a, breite) {
    return bit(a, breite - 1) === 1;
}
// Mit Vorzeichen auf 64 Bit ausdehnen, damit Rechnen und Teilen stimmen.
function dehne(a, breite, vorz) {
    const m = maske(a, breite);
    if (!vorz || breite === 64 || !negativ(m, breite))
        return m;
    return oder(m, nicht(maske([0xffff, 0xffff, 0xffff, 0xffff], breite)));
}

function ziffer(z) {
    const c = z.charCodeAt(0);
    return c >= 48 && c <= 57 ? c - 48 : c >= 97 && c <= 102 ? c - 87 : -1;
}

// Rechnung lesen. → { wert } oder { fehler: "leer"|"zeichen"|"klammer"|"null"|"gross" }
function rechne(roh, basis, breite, vorz) {
    let s = String(roh).toLowerCase().replace(/\s+/g, "").replace(/[×·]/g, "*").replace(/÷/g, "/").replace(/−/g, "-").replace(/¬/g, "~").replace(/=$/, "");
    if (s === "")
        return { fehler: "leer" };
    // Fehlende Klammern am Ende ergänzen, wie man es meint
    let offen = 0;
    for (const z of s)
        offen += z === "(" ? 1 : z === ")" ? -1 : 0;
    if (offen < 0)
        return { fehler: "klammer" };
    s += ")".repeat(offen);
    let i = 0;
    const FEHLER = {};
    let grund = "zeichen";
    function wirf(g) {
        grund = g;
        throw FEHLER;
    }
    const voll = maske([0xffff, 0xffff, 0xffff, 0xffff], breite);
    function zahl() {
        let b = basis;
        if (s[i] === "0" && s[i + 1] === "x") {
            b = 16;
            i += 2;
        } else if (s[i] === "0" && (s[i + 1] === "b" || s[i + 1] === "o") && basis <= 10) {
            b = s[i + 1] === "b" ? 2 : 8;
            i += 2;
        }
        let v = [0, 0, 0, 0], n = 0;
        const B = aus(b);
        while (i < s.length) {
            if (s[i] === "'" || s[i] === "_") { // Trenner wie 1111_0000
                i++;
                continue;
            }
            const d = ziffer(s[i]);
            if (d < 0 || d >= b)
                break;
            const neu = plus(mal(v, B), aus(d));
            // Überlauf über 64 Bit erkennen: zurückteilen muss den alten Wert ergeben
            if (vergleich(teile(weniger(neu, aus(d)), B).q, v) !== 0)
                wirf("gross");
            v = neu;
            n++;
            i++;
        }
        if (n === 0)
            wirf("zeichen");
        if (vergleich(v, voll) > 0)
            wirf("gross");
        return dehne(v, breite, vorz);
    }
    function einzel() {
        if (s[i] === "-") {
            i++;
            return minus(einzel());
        }
        if (s[i] === "+") {
            i++;
            return einzel();
        }
        if (s[i] === "~") {
            i++;
            return dehne(nicht(einzel()), breite, vorz);
        }
        if (s[i] === "(") {
            i++;
            const v = oderAusdruck();
            if (s[i] !== ")")
                wirf("klammer");
            i++;
            return v;
        }
        return zahl();
    }
    function produkt() {
        let v = einzel();
        while (s[i] === "*" || s[i] === "/" || s[i] === "%") {
            const o = s[i++];
            const w = einzel();
            if (o === "*")
                v = dehne(mal(v, w), breite, vorz);
            else {
                const a = dehne(v, breite, vorz), b = dehne(w, breite, vorz);
                if (istNull(maske(b, breite)))
                    wirf("null");
                const na = vorz && negativ(a, 64), nb = vorz && negativ(b, 64);
                const t = teile(na ? minus(a) : a, nb ? minus(b) : b);
                // Wie in C: Quotient Richtung null, Rest mit dem Vorzeichen des Geteilten
                v = o === "/" ? (na !== nb ? minus(t.q) : t.q) : (na ? minus(t.r) : t.r);
                v = dehne(v, breite, vorz);
            }
        }
        return v;
    }
    function summe() {
        let v = produkt();
        while (s[i] === "+" || s[i] === "-") {
            const o = s[i++];
            const w = produkt();
            v = dehne(o === "+" ? plus(v, w) : weniger(v, w), breite, vorz);
        }
        return v;
    }
    function schieben() {
        let v = summe();
        while ((s[i] === "<" && s[i + 1] === "<") || (s[i] === ">" && s[i + 1] === ">")) {
            const o = s[i];
            i += 2;
            const n = maske(summe(), breite);
            const k = n[1] | n[2] | n[3] ? 64 : Math.min(64, n[0]);
            let a = dehne(v, breite, vorz);
            const oben = o === ">" && vorz && negativ(a, 64) ? 1 : 0;
            for (let j = 0; j < k; j++)
                a = o === "<" ? links1(a) : rechts1(a, oben);
            v = dehne(a, breite, vorz);
        }
        return v;
    }
    function undAusdruck() {
        let v = schieben();
        while (s[i] === "&") {
            i++;
            v = und(v, schieben());
        }
        return v;
    }
    function xorAusdruck() {
        let v = undAusdruck();
        while (s[i] === "^") {
            i++;
            v = entweder(v, undAusdruck());
        }
        return v;
    }
    function oderAusdruck() {
        let v = xorAusdruck();
        while (s[i] === "|") {
            i++;
            v = oder(v, xorAusdruck());
        }
        return v;
    }
    try {
        const v = oderAusdruck();
        if (i !== s.length)
            return { fehler: s[i] === ")" ? "klammer" : "zeichen" };
        return { wert: maske(v, breite) };
    } catch (e) {
        if (e === FEHLER)
            return { fehler: grund };
        throw e;
    }
}

// Wert als Text in einer Basis. Zehner mit Vorzeichen, die anderen als Bitmuster der Breite.
// gruppe: Hex/Bin in Vierern, Oktal in Dreiern, Zehner mit Tausendertrenner (trenner, leer = keiner).
function text(a, basis, breite, vorz, gruppe, trenner) {
    let v = maske(a, breite);
    let neg = false;
    if (basis === 10 && vorz && negativ(v, breite)) {
        neg = true;
        v = maske(minus(dehne(v, breite, true)), 64);
    }
    let z = "";
    if (istNull(v))
        z = "0";
    const B = aus(basis);
    while (!istNull(v)) {
        const t = teile(v, B);
        z = "0123456789ABCDEF"[t.r[0]] + z;
        v = t.q;
    }
    if (gruppe) {
        const n = basis === 10 ? 3 : basis === 8 ? 3 : 4;
        const sep = basis === 10 ? (trenner ?? "") : " ";
        if (sep !== "") {
            let g = "";
            for (let k = 0; k < z.length; k++) {
                if (k > 0 && (z.length - k) % n === 0)
                    g += sep;
                g += z[k];
            }
            z = g;
        }
    }
    return (neg ? "-" : "") + z;
}
// Als JavaScript-Zahl (für den Verlauf; ab 2⁵³ nur ungefähr).
function zahlWert(a, breite, vorz) {
    let v = maske(a, breite);
    const neg = vorz && negativ(v, breite);
    if (neg)
        v = maske(minus(dehne(v, breite, true)), 64);
    const n = ((v[3] * 65536 + v[2]) * 65536 + v[1]) * 65536 + v[0];
    return neg ? -n : n;
}
// Darf diese Ziffer in dieser Basis stehen?
function erlaubt(z, basis) {
    const d = ziffer(String(z).toLowerCase());
    return d >= 0 && d < basis;
}
