.pragma library
.import "../../module/suche/Treffer.js" as Treffer
.import "Runden.js" as Runden
// Wissenschaftlich rechnen auf dem Leser der Suche: Funktionen, Fakultät und Konstanten werden
// von innen nach außen zu Zahlen, den Rest rechnet Treffer.rechne. Kein eval.

const FUNKTIONEN = {
    sin: (x, g) => Math.sin(g ? x * Math.PI / 180 : x),
    cos: (x, g) => Math.cos(g ? x * Math.PI / 180 : x),
    tan: (x, g) => Math.tan(g ? x * Math.PI / 180 : x),
    asin: (x, g) => Math.asin(x) * (g ? 180 / Math.PI : 1),
    acos: (x, g) => Math.acos(x) * (g ? 180 / Math.PI : 1),
    atan: (x, g) => Math.atan(x) * (g ? 180 / Math.PI : 1),
    ln: x => Math.log(x),
    log: x => Math.log10(x),
    lg: x => Math.log10(x),
    abs: x => Math.abs(x),
    sqrt: x => Math.sqrt(x),
    wurzel: x => Math.sqrt(x)
};
const NAMEN = "asin|acos|atan|sin|cos|tan|ln|log|lg|abs|sqrt|wurzel";

// Zahl als Text, den Treffer.rechne lesen kann (keine e-Schreibweise).
function wort(v) {
    const t = String(v);
    const m = /^(-?[\d.]+)e([-+]\d+)$/.exec(t);
    return "(" + (m ? m[1] + "*10^(" + Number(m[2]) + ")" : t) + ")";
}

function fakultaet(n) {
    if (n < 0 || n !== Math.floor(n) || n > 170)
        return NaN;
    let v = 1;
    for (let i = 2; i <= n; i++)
        v *= i;
    return v;
}

// Ergebnis oder null. grad: Winkel in Grad. vorher: Wert für „ans".
function rechne(roh, grad, vorher) {
    let s = String(roh).toLowerCase().replace(/\s+/g, "").replace(/[×·]/g, "*").replace(/÷/g, "/").replace(/−/g, "-").replace(/²/g, "^2").replace(/³/g, "^3").replace(/=$/, "");
    if (s === "")
        return null;
    s = s.replace(/ans/g, wort(vorher || 0)).replace(/π/g, "pi");
    s = s.replace(/(\d)e([-+]?\d+)/g, "$1*10^($2)");
    // „e" allein ist die Eulersche Zahl, nicht der Teil eines Wortes.
    s = s.replace(/(^|[^a-z])e(?![a-z])/g, (_, a) => a + wort(Math.E));
    // „sin30" → „sin(30)"
    s = s.replace(new RegExp("(" + NAMEN + ")(-?[\\d.,]+|pi)", "g"), "$1($2)");
    // Malzeichen, die man nicht schreibt: 2(3), (1)(2), 2pi, 3sin(…)
    s = s.replace(/(\d|\))(?=\(|pi|[a-z]{2,})/g, "$1*").replace(/(pi|\))(?=\d)/g, "$1*");
    for (let runde = 0; runde < 200; runde++) {
        // Die letzte Funktion hat keine weitere in ihrer Klammer.
        let m = null, x;
        const suche = new RegExp("(" + NAMEN + ")\\(", "g");
        while ((x = suche.exec(s)) !== null)
            m = x;
        if (m) {
            const von = m.index + m[0].length;
            let bis = von, tiefe = 1;
            for (; bis < s.length && tiefe > 0; bis++)
                tiefe += s[bis] === "(" ? 1 : s[bis] === ")" ? -1 : 0;
            if (tiefe > 0)
                return null;
            const innen = rechne(s.slice(von, bis - 1), grad, vorher);
            if (innen === null)
                return null;
            const v = FUNKTIONEN[m[1]](innen, grad);
            if (!isFinite(v))
                return null;
            s = s.slice(0, m.index) + wort(Math.abs(v) < 1e-13 ? 0 : v) + s.slice(bis);
            continue;
        }
        // Fakultät hinter einer Zahl oder Klammer
        const i = s.indexOf("!");
        if (i > 0) {
            let a = i - 1;
            if (s[a] === ")") {
                let tiefe = 0;
                for (; a >= 0; a--) {
                    tiefe += s[a] === ")" ? 1 : s[a] === "(" ? -1 : 0;
                    if (tiefe === 0)
                        break;
                }
                if (a < 0)
                    return null;
            } else
                while (a > 0 && /[\d.,]/.test(s[a - 1]))
                    a--;
            const innen = teil(s.slice(a, i));
            const v = innen === null ? NaN : fakultaet(innen);
            if (!isFinite(v))
                return null;
            s = s.slice(0, a) + wort(v) + s.slice(i + 1);
            continue;
        }
        break;
    }
    if (/[a-oq-vx-z!]/.test(s.replace(/pi/g, "")))
        return null;
    return teil(s);
}
function teil(s) {
    const v = Treffer.rechne("(" + s + ")");
    return v === null || !isFinite(v) ? null : v;
}

// Für die Anzeige: höchstens 12 gültige Stellen, sehr groß oder klein in Zehnerpotenzen.
function zeige(v, gebiet) {
    if (v === null || v === undefined || !isFinite(v))
        return "";
    const r = parseFloat(v.toPrecision(12));
    if (r !== 0 && (Math.abs(r) >= 1e15 || Math.abs(r) < 1e-5)) {
        const [m, e] = r.toExponential(6).split("e");
        const hoch = String(Number(e)).replace(/./g, z => "⁻⁰¹²³⁴⁵⁶⁷⁸⁹"["-0123456789".indexOf(z)]);
        return Number(parseFloat(m)).toLocaleString(gebiet, "f", (String(parseFloat(m)).split(".")[1] || "").length) + " × 10" + hoch;
    }
    return Number(r).toLocaleString(gebiet, "f", Treffer.stellen(r));
}
// Für Einheiten: höchstens 4 Nachkommastellen (39,3701), sehr groß oder klein wie zeige().
function kurz(v, gebiet) {
    const k = Runden.knapp(v);
    if (k === null)
        return "";
    const a = Math.abs(v);
    if (a !== 0 && (a >= 1e15 || a < 1e-6)) {
        const [m, e] = v.toExponential(3).split("e");
        const k2 = Runden.knapp(Number(m));
        const hoch = String(Number(e)).replace(/./g, z => "⁻⁰¹²³⁴⁵⁶⁷⁸⁹"["-0123456789".indexOf(z)]);
        return Number(k2.wert).toLocaleString(gebiet, "f", k2.stellen) + " × 10" + hoch;
    }
    return Number(k.wert).toLocaleString(gebiet, "f", k.stellen);
}
// Zum Weiterrechnen im Eingabefeld: ohne Tausenderpunkte, mit dem Komma der Sprache.
function roh(v, deutsch) {
    const t = String(parseFloat(v.toPrecision(12)));
    if (t.includes("e"))
        return wort(parseFloat(v.toPrecision(12))).slice(1, -1);
    return deutsch ? t.replace(".", ",") : t;
}
// Für die Anzeige von Rechnungen: echte Rechenzeichen statt * / -.
function schoen(a) {
    return String(a).replace(/\ba(sin|cos|tan)\(/g, "$1⁻¹(").replace(/\*/g, "×").replace(/\//g, "÷").replace(/(^|[^eE])-/g, "$1−");
}
