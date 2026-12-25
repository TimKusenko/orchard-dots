.pragma library
// Der Editor der Notizen, reine Textarbeit (mit node getestet, siehe tests/notizen_editor_test.js).
//
// Grundidee: Die Schreibfläche ist ein TextEdit mit Rich Text, dessen reiner Text Zeichen für Zeichen
// die Markdown-Datei ist (davor ein unsichtbarer Kopf-Absatz, damit jede Zeile samt Absatzformat ersetzt
// werden kann). Markdown-Zeichen bleiben im Text, werden aber versteckt (1 px, durchsichtig) und erst
// gezeigt, wenn der Cursor im Element steht. So stimmen Cursor, Auswahl und Kopieren immer, und die
// Datei bleibt genau die Datei.

const VERSTECKT = "font-size:0.1pt;color:transparent;"; // 0.1 pt: wirklich ohne Breite

function weg(t) {
    return String(t).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}
function tiefe(einzug) {
    return Math.min(6, Math.floor(einzug.replace(/\t/g, "    ").length / 2));
}

// --- Zeilen erkennen ---
// → [{ art, … }] je Zeile. art: absatz, leer, titel (ebene, marke), punkt/aufgabe/nummer (ebene, marke,
// an, stelle, nummer), zitat (marke), zaun, code, tabelle (kopf), trenn, linie, bild (ziel), kopf (YAML).
// marke = Länge des Vorlaufs („## “, „  - [ ] “), der versteckt ist und den der Cursor überspringt.
function analysiere(md) {
    const z = String(md).split("\n"), aus = [];
    let zaun = null, kopfEnde = -1;
    if (z[0] === "---") {
        const e = z.indexOf("---", 1);
        if (e > 0)
            kopfEnde = e;
    }
    for (let i = 0; i < z.length; i++) {
        const s = z[i];
        let m;
        if (i <= kopfEnde) {
            aus.push({ art: "kopf" });
            continue;
        }
        if (zaun) {
            if (zaun.test(s)) {
                aus.push({ art: "zaun", ende: true });
                zaun = null;
            } else
                aus.push({ art: "code" });
            continue;
        }
        if ((m = /^\s{0,3}(`{3,}|~{3,})(.*)$/.exec(s)) && !(m[1][0] === "`" && m[2].includes("`"))) {
            zaun = new RegExp("^\\s{0,3}" + (m[1][0] === "`" ? "`" : "~") + "{" + m[1].length + ",}\\s*$");
            aus.push({ art: "zaun", sprache: m[2].trim() });
            continue;
        }
        aus.push(zeileArt(s));
    }
    for (let i = 0; i + 1 < aus.length; i++)
        if (aus[i].art === "tabelle" && aus[i + 1].art === "trenn")
            aus[i].kopf = true;
    return aus;
}

// Art einer einzelnen Zeile ohne Zusammenhang (Codezaun und Kopfdaten kennt analysiere)
function zeileArt(s) {
    let m;
    if (s.trim() === "")
        return { art: "leer" };
    if ((m = /^(\s{0,3})(#{1,6})(\s+)/.exec(s)))
        return { art: "titel", ebene: m[2].length, marke: m[0].length };
    if (/^\s{0,3}([-*_])(\s*\1){2,}\s*$/.test(s))
        return { art: "linie" };
    if ((m = /^\s*!\[[^\]]*\]\(<?([^)<>]+?)>?(?:\s+"[^"]*")?\)\s*$/.exec(s)) || (m = /^\s*!\[\[([^\]|]+)(?:\|[^\]]*)?\]\]\s*$/.exec(s)))
        return { art: "bild", ziel: m[1].trim() };
    if ((m = /^(\s*)([-*+])(\s+)\[([ xX])\](\s+|$)/.exec(s)))
        return { art: "aufgabe", ebene: tiefe(m[1]), marke: m[0].length, an: m[4] !== " ", stelle: m[1].length + m[2].length + m[3].length + 1 };
    if ((m = /^(\s*)([-*+])(\s+)/.exec(s)))
        return { art: "punkt", ebene: tiefe(m[1]), marke: m[0].length };
    if ((m = /^(\s*)(\d{1,9}[.)])(\s+)/.exec(s)))
        return { art: "nummer", ebene: tiefe(m[1]), marke: m[0].length, nummer: m[2] };
    if ((m = /^\s{0,3}>\s?/.exec(s)))
        return { art: "zitat", marke: m[0].length };
    if (/^\s*\|/.test(s)) {
        const rohr = [];
        for (let k = s.indexOf("|"); k >= 0; k = s.indexOf("|", k + 1))
            if (s[k - 1] !== "\\")
                rohr.push(k);
        return { art: /^\s*\|?(\s*:?-+:?\s*\|)+\s*(:?-+:?\s*)?$/.test(s) ? "trenn" : "tabelle", rohr: rohr };
    }
    return { art: "absatz" };
}

// Nach einer Änderung innerhalb von Zeile i: nur diese Zeile neu erkennen, wenn kein Zusammenhang
// betroffen ist (Codezaun, Kopfdaten). → neue Liste oder null (dann alles neu erkennen)
function aendereZeile(info, md, anf, i) {
    const alt = info[i];
    if (!alt || alt.art === "code" || alt.art === "zaun" || alt.art === "kopf")
        return null;
    const ende = i + 1 < anf.length ? anf[i + 1] - 1 : md.length;
    const s = md.slice(anf[i], ende);
    if (/^\s{0,3}(`{3,}|~{3,})/.test(s) || (i === 0 && s === "---"))
        return null;
    const l = info.slice();
    l[i] = zeileArt(s);
    for (const k of [i - 1, i])
        if (l[k] && l[k].art === "tabelle") {
            l[k] = Object.assign({}, l[k]);
            if (l[k + 1] && l[k + 1].art === "trenn")
                l[k].kopf = true;
            else
                delete l[k].kopf;
        }
    return l;
}

// Block (Tabelle, Linie, Vorlage …) an Zeile z einsetzen: eine leere Zeile wird ersetzt, sonst kommt der
// Block danach. Davor und danach steht eine Leerzeile, damit andere Markdown-Programme ihn genauso lesen
// (eine Linie direkt unter Text wäre sonst eine Überschrift). → { von, bis, neu, a } (a = Cursor)
function blockEinsetzen(md, anf, z, text, cursorIn) {
    const zl = i => md.slice(anf[i], i + 1 < anf.length ? anf[i + 1] - 1 : md.length);
    const leer = zl(z).trim() === "";
    const von = leer ? anf[z] : anf[z] + zl(z).length;
    const bis = leer ? anf[z] + zl(z).length : von;
    const vorne = leer ? (z > 0 && zl(z - 1).trim() !== "" ? "\n" : "") : "\n\n";
    const danach = z + 1 < anf.length && zl(z + 1).trim() !== "" && !text.endsWith("\n") ? "\n" : "";
    return { von: von, bis: bis, neu: vorne + text + danach, a: von + vorne.length + (cursorIn ?? text.length) };
}

// Anfang jeder Zeile im Text
function anfaenge(md) {
    const l = [0];
    for (let i = md.indexOf("\n"); i >= 0; i = md.indexOf("\n", i + 1))
        l.push(i + 1);
    return l;
}
// Zeile zu einer Stelle (binäre Suche in den Anfängen)
function zeileVon(anf, pos) {
    let a = 0, b = anf.length - 1;
    while (a < b) {
        const m = (a + b + 1) >> 1;
        if (anf[m] <= pos)
            a = m;
        else
            b = m - 1;
    }
    return a;
}

// --- Formatierung einer Zeile ---
// f: { text, leise, akzent, code, mark, fest, groesse, titel: [px je Ebene 1–6], bildH: { ziel: px } }

function blockStil(info, f) {
    let s = "margin-top:0px;margin-bottom:0px;margin-right:0px;margin-left:0px;white-space:pre-wrap;";
    const a = info.art;
    s += "line-height:" + (a === "titel" ? 115 : a === "code" || a === "zaun" || a === "tabelle" || a === "trenn" || a === "kopf" ? 125 : 132) + "%;";
    if (a === "titel")
        s += "margin-top:" + [0, 18, 14, 10, 8, 6, 6][info.ebene] + "px;margin-bottom:" + [0, 6, 4, 2, 2, 2, 2][info.ebene] + "px;";
    else if (a === "punkt" || a === "aufgabe" || a === "nummer")
        s += "margin-left:" + (28 * (info.ebene + 1)) + "px;";
    else if (a === "zitat")
        s += "margin-left:22px;";
    else if (a === "code" || a === "zaun")
        s += "margin-left:16px;margin-right:16px;";
    else if (a === "tabelle" || a === "trenn")
        s += "margin-left:10px;";
    else if (a === "bild")
        s += "margin-bottom:" + Math.round(((f.bildH || {})[info.ziel] || 200) + 12) + "px;";
    return s;
}

function span(stil, t) {
    return t === "" ? "" : '<span style="white-space:pre-wrap;' + stil + '">' + weg(t) + "</span>";
}

const WORT = /[0-9A-Za-z_\u00C0-\u024F\u0370-\u03FF\u0400-\u04FF]/;
const ZEICHEN_TAG = /[0-9A-Za-z_\u00C0-\u024F\u0370-\u03FF\u0400-\u04FF/-]/;

// Elemente innerhalb einer Zeile: [{ art, von, bis, marken: [[von,bis]…], inhalt: [von,bis], ziel }]
// Stellen relativ zu s. art: code, wiki, link, fett, kursiv, durch, mark, url, tag
function elemente(s, von, bis) {
    if (von === undefined) {
        von = 0;
        bis = s.length;
    }
    const aus = [];
    let i = von;
    const paar = (zeichen, art) => {
        const n = zeichen.length;
        if (i + n >= bis || /\s/.test(s[i + n]))
            return false;
        let j = s.indexOf(zeichen, i + n + 1);
        while (j >= 0 && j + n <= bis && (/\s/.test(s[j - 1]) || (n === 1 && s[j + 1] === zeichen) || (n === 1 && zeichen === "_" && WORT.test(s[j + 1] || ""))))
            j = s.indexOf(zeichen, j + (n === 1 && s[j + 1] === zeichen ? 2 : 1));
        if (j < 0 || j + n > bis)
            return false;
        aus.push({ art: art, von: i, bis: j + n, marken: [[i, i + n], [j, j + n]], inhalt: [i + n, j] });
        i = j + n;
        return true;
    };
    while (i < bis) {
        const c = s[i], c2 = s.slice(i, i + 2);
        if (c === "\\" && i + 1 < bis && /[!-\/:-@\[-`{-~]/.test(s[i + 1])) {
            i += 2;
            continue;
        }
        if (c === "`") {
            let n = 1;
            while (s[i + n] === "`")
                n++;
            const zu = s.indexOf("`".repeat(n), i + n);
            if (zu >= 0 && zu + n <= bis && s[zu + n] !== "`") {
                aus.push({ art: "code", von: i, bis: zu + n, marken: [[i, i + n], [zu, zu + n]], inhalt: [i + n, zu] });
                i = zu + n;
                continue;
            }
            i += n;
            continue;
        }
        if (c2 === "[[") {
            const zu = s.indexOf("]]", i + 2);
            if (zu > i + 2 && zu + 2 <= bis && s.slice(i + 2, zu).indexOf("\n") < 0) {
                const strich = s.indexOf("|", i + 2);
                const t0 = strich > 0 && strich < zu ? strich + 1 : i + 2;
                aus.push({ art: "wiki", von: i, bis: zu + 2, marken: [[i, t0], [zu, zu + 2]], inhalt: [t0, zu], ziel: s.slice(i + 2, strich > 0 && strich < zu ? strich : zu) });
                i = zu + 2;
                continue;
            }
        }
        if (c === "[" || c2 === "![") {
            const a = c === "[" ? i : i + 1;
            const zu = s.indexOf("]", a + 1);
            if (zu > 0 && zu < bis && s[zu + 1] === "(") {
                const ende = s.indexOf(")", zu + 2);
                if (ende > 0 && ende < bis) {
                    aus.push({ art: "link", von: i, bis: ende + 1, marken: [[i, a + 1], [zu, ende + 1]], inhalt: [a + 1, zu], ziel: s.slice(zu + 2, ende).trim().replace(/^<|>$/g, "").split(/\s+"/)[0] });
                    i = ende + 1;
                    continue;
                }
            }
        }
        if ((c2 === "**" || c2 === "__") && paar(c2, "fett"))
            continue;
        if (c2 === "~~" && paar("~~", "durch"))
            continue;
        if (c2 === "==" && paar("==", "mark"))
            continue;
        if (c === "*" && s[i + 1] !== "*" && paar("*", "kursiv"))
            continue;
        if (c === "_" && s[i + 1] !== "_" && !WORT.test(s[i - 1] || "") && paar("_", "kursiv"))
            continue;
        if ((c === "h") && /^https?:\/\//.test(s.slice(i, i + 8)) && !WORT.test(s[i - 1] || "")) {
            let j = i;
            while (j < bis && !/[\s<>\]\)]/.test(s[j]))
                j++;
            while (j > i && /[.,;:!?'"]/.test(s[j - 1]))
                j--;
            aus.push({ art: "url", von: i, bis: j, marken: [], inhalt: [i, j], ziel: s.slice(i, j) });
            i = j;
            continue;
        }
        if (c === "#" && (i === 0 || /\s/.test(s[i - 1])) && /[A-Za-z_\u00C0-\u024F\u0370-\u03FF\u0400-\u04FF]/.test(s[i + 1] || "")) {
            let j = i + 1;
            while (j < bis && ZEICHEN_TAG.test(s[j]))
                j++;
            aus.push({ art: "tag", von: i, bis: j, marken: [], inhalt: [i, j] });
            i = j;
            continue;
        }
        i++;
    }
    return aus;
}

function stilVon(art, f) {
    switch (art) {
    case "fett":
        return "font-weight:700;";
    case "kursiv":
        return "font-style:italic;";
    case "durch":
        return "text-decoration:line-through;color:" + f.leise + ";";
    case "mark":
        return "background-color:" + f.mark + ";";
    case "code":
        return "font-family:'" + f.fest + "';background-color:" + f.code + ";";
    case "link":
    case "url":
        return "color:" + f.akzent + ";text-decoration:underline;";
    case "wiki":
    case "tag":
        return "color:" + f.akzent + ";";
    }
    return "";
}

// Teil s[von,bis) mit Grundstil; abs = Stelle von s[0] im ganzen Text; cursor = Stelle oder -1.
// aktiv sammelt die Anfänge der Elemente, in denen der Cursor steht.
function innen(s, von, bis, abs, cursor, grund, f, aktiv) {
    let aus = "", i = von;
    for (const e of elemente(s, von, bis)) {
        aus += span(grund, s.slice(i, e.von));
        const an = cursor >= abs + e.von && cursor <= abs + e.bis;
        if (an)
            aktiv.push(abs + e.von);
        const stil = grund + stilVon(e.art, f);
        const marke = an ? grund + "color:" + f.leise + ";" : grund + VERSTECKT;
        let j = e.von;
        for (const m of e.marken) {
            if (m[0] > j)
                aus += e.art === "code" || e.art === "url" || e.art === "tag" ? span(stil, s.slice(j, m[0])) : innen(s, j, m[0], abs, cursor, stil, f, aktiv);
            aus += span(marke, s.slice(m[0], m[1]));
            j = m[1];
        }
        if (j < e.bis)
            aus += e.art === "code" || e.art === "url" || e.art === "tag" || e.art === "wiki" ? span(stil, s.slice(j, e.bis)) : innen(s, j, e.bis, abs, cursor, stil, f, aktiv);
        i = e.bis;
    }
    return aus + span(grund, s.slice(i, bis));
}

// Eine Zeile → { html (Inhalt ohne <p>), aktiv (Schlüssel: was der Cursor aufdeckt) }
function zeileHtml(s, info, abs, cursor, f) {
    const aktiv = [];
    const hier = cursor >= abs && cursor <= abs + s.length;
    const fest = "font-family:'" + f.fest + "';";
    const klein = "font-size:" + Math.round(f.groesse * 0.86) + "px;";
    let h = "";
    switch (info.art) {
    case "leer":
        break;
    case "kopf":
        h = span(fest + klein + "color:" + f.leise + ";", s);
        break;
    case "zaun":
        if (hier)
            aktiv.push("z");
        h = span(hier ? fest + klein + "color:" + f.leise + ";" : "font-size:6px;color:transparent;", s);
        break;
    case "code":
        h = span(fest + "font-size:" + Math.round(f.groesse * 0.92) + "px;", s);
        break;
    case "titel":
        {
            const groesse = "font-size:" + f.titel[info.ebene - 1] + "px;font-weight:700;";
            const zeig = cursor >= abs && cursor <= abs + info.marke;
            if (zeig)
                aktiv.push("t");
            h = span(zeig ? groesse + "color:" + f.leise + ";" : VERSTECKT, s.slice(0, info.marke)) + innen(s, info.marke, s.length, abs, cursor, groesse, f, aktiv);
        }
        break;
    case "punkt":
    case "nummer":
    case "zitat":
        h = span(VERSTECKT, s.slice(0, info.marke)) + innen(s, info.marke, s.length, abs, cursor, info.art === "zitat" ? "color:" + f.leise + ";" : "", f, aktiv);
        break;
    case "aufgabe":
        h = span(VERSTECKT, s.slice(0, info.marke)) + innen(s, info.marke, s.length, abs, cursor, info.an ? "color:" + f.leise + ";text-decoration:line-through;" : "", f, aktiv);
        break;
    case "trenn":
        // Trennzeile unter dem Kopf: nur am Cursor zu sehen, sonst ein schmaler Abstand
        if (hier)
            aktiv.push("r");
        h = span(hier ? fest + "color:" + f.leise + ";" : fest + "font-size:5px;color:transparent;", s);
        break;
    case "tabelle":
        {
            // Die Striche zeichnet die Deko als Raster; in der Zeile mit dem Cursor sind sie zu sehen.
            if (hier)
                aktiv.push("r");
            const grund = fest + (info.kopf ? "font-weight:700;" : "");
            const strich = span.bind(null, fest + (hier ? "color:" + f.leise + ";" : "color:transparent;"));
            let i = 0;
            for (const k of info.rohr || []) {
                h += innen(s, i, k, abs, cursor, grund, f, aktiv) + strich("|");
                i = k + 1;
            }
            h += innen(s, i, s.length, abs, cursor, grund, f, aktiv);
        }
        break;
    case "linie":
        if (hier)
            aktiv.push("l");
        h = span(hier ? "color:" + f.leise + ";" : "color:transparent;", s);
        break;
    case "bild":
        if (hier)
            aktiv.push("b");
        h = span(hier ? klein + "color:" + f.leise + ";" : VERSTECKT, s);
        break;
    default:
        h = innen(s, 0, s.length, abs, cursor, "", f, aktiv);
    }
    return { html: h, aktiv: aktiv.join(",") };
}

function absatz(s, info, abs, cursor, f) {
    const stil = blockStil(info, f);
    if (s === "")
        return { html: '<p style="-qt-paragraph-type:empty;' + stil + '"><br /></p>', aktiv: "" };
    const z = zeileHtml(s, info, abs, cursor, f);
    return { html: '<p style="' + stil + '">' + z.html + "</p>", aktiv: z.aktiv };
}

// Unsichtbarer Kopf-Absatz: Stelle 0 im TextEdit; jede echte Zeile liegt dahinter (Versatz 1).
const KOPF = '<p style="-qt-paragraph-type:empty;margin-top:0px;margin-bottom:0px;font-size:1px;"><br /></p>';

// Ganzes Dokument → HTML
function dokument(md, info, cursor, f) {
    const z = String(md).split("\n"), aus = [KOPF];
    let abs = 0;
    for (let i = 0; i < z.length; i++) {
        aus.push(absatz(z[i], info[i], abs, cursor, f).html);
        abs += z[i].length + 1;
    }
    return aus.join("");
}

// Zeilen a..b (einschließlich) als Absätze, zum Einsetzen hinter das Ende der Zeile davor:
// das erste „<p>“ mit Platzhalter verschmilzt mit der Zeile davor und wird danach entfernt.
function stueck(md, info, anf, a, b, cursor, f) {
    const z = String(md).split("\n"), aus = ["<p>\u200b</p>"];
    for (let i = a; i <= b; i++)
        aus.push(absatz(z[i], info[i], anf[i], cursor, f).html);
    return aus.join("");
}

// Schlüssel des Absatzformats je Zeile (ändert er sich, muss die Zeile samt Format ersetzt werden)
function blockSchluessel(md, info, f) {
    const z = String(md).split("\n");
    return info.map((x, i) => (z[i] === "" ? "leer;" : "") + blockStil(x, f));
}

// --- Cursor ---
// Versteckter Vorlauf (Liste, Aufgabe, Nummer, Zitat) ist kein Platz für den Cursor:
// hinein → ans Ende des Vorlaufs; von dort nach links → ans Ende der Zeile davor.
function schnapp(md, info, anf, alt, neu) {
    const i = zeileVon(anf, neu), x = info[i];
    if (!x || !x.marke || x.art === "titel")
        return neu;
    const ls = anf[i], ende = ls + x.marke;
    if (neu < ls || neu >= ende)
        return neu;
    if (alt === ende && neu === ende - 1 && ls > 0)
        return ls - 1;
    return ende;
}

// --- Änderungen erkennen ---
function unterschied(a, b, hinweis) {
    const n = Math.min(a.length, b.length);
    let p = 0;
    // Hinweis (Cursorstelle): der Anfang davor ist meist gleich – nativ vergleichen statt Zeichen für Zeichen
    if (hinweis > 64 && hinweis < n && a.slice(0, hinweis - 32) === b.slice(0, hinweis - 32))
        p = hinweis - 32;
    while (p < n && a.charCodeAt(p) === b.charCodeAt(p))
        p++;
    let s = 0;
    while (s < n - p && a.charCodeAt(a.length - 1 - s) === b.charCodeAt(b.length - 1 - s))
        s++;
    return { pos: p, alt: a.slice(p, a.length - s), neu: b.slice(p, b.length - s) };
}

// --- Rückgängig ---
// verlauf: { schritte: [{ pos, alt, neu, vor, nach, zeit }], i }. Tippen wird wortweise zusammengefasst.
function neuerVerlauf() {
    return { schritte: [], i: 0 };
}
function merke(v, d, vor, nach, zeit, zusammen) {
    v.schritte.length = v.i;
    const l = v.schritte[v.i - 1];
    const tippt = d.alt === "" && d.neu.length === 1 && d.neu !== "\n";
    const loescht = d.neu === "" && d.alt.length === 1;
    if (l && zusammen !== false && zeit - l.zeit < 1500) {
        if (tippt && l.alt === "" && l.neu !== "" && d.pos === l.pos + l.neu.length && !(/\s$/.test(l.neu) && /\S/.test(l.neu) && !/\s/.test(d.neu)) && l.neu.indexOf("\n") < 0) {
            l.neu += d.neu;
            l.nach = nach;
            l.zeit = zeit;
            return v;
        }
        if (loescht && l.neu === "" && l.alt !== "" && l.alt.indexOf("\n") < 0 && d.alt !== "\n") {
            if (d.pos + 1 === l.pos) {
                l.pos = d.pos;
                l.alt = d.alt + l.alt;
                l.nach = nach;
                l.zeit = zeit;
                return v;
            }
            if (d.pos === l.pos) {
                l.alt += d.alt;
                l.nach = nach;
                l.zeit = zeit;
                return v;
            }
        }
    }
    v.schritte.push({ pos: d.pos, alt: d.alt, neu: d.neu, vor: vor, nach: nach, zeit: zeit });
    if (v.schritte.length > 500)
        v.schritte.splice(0, v.schritte.length - 500);
    v.i = v.schritte.length;
    return v;
}
// Alle Schritte ab Stelle ab zu einem einzigen machen (z. B. „/tab“ wählen = Text weg + Tabelle rein)
function verbinde(v, ab, vorher, nachher) {
    if (v.i - ab < 2)
        return v;
    const d = unterschied(vorher, nachher);
    const s = { pos: d.pos, alt: d.alt, neu: d.neu, vor: v.schritte[ab].vor, nach: v.schritte[v.i - 1].nach, zeit: v.schritte[v.i - 1].zeit };
    v.schritte.splice(ab, v.i - ab, s);
    v.i = ab + 1;
    return v;
}
// → { von, bis, neu, cursor } oder null
function zurueck(v) {
    if (v.i <= 0)
        return null;
    const s = v.schritte[--v.i];
    return { von: s.pos, bis: s.pos + s.neu.length, neu: s.alt, cursor: s.vor };
}
function wieder(v) {
    if (v.i >= v.schritte.length)
        return null;
    const s = v.schritte[v.i++];
    return { von: s.pos, bis: s.pos + s.alt.length, neu: s.neu, cursor: s.nach };
}

// --- Befehle (geben { von, bis, neu, a, b } zurück: ersetze [von,bis) durch neu, dann Auswahl a..b) ---

// Fett, kursiv … um die Auswahl; ohne Auswahl um das Wort am Cursor, sonst ein leeres Paar.
function umschalte(md, a, b, z) {
    if (a > b)
        [a, b] = [b, a];
    const n = z.length;
    if (a === b) {
        let x = a, y = a;
        while (x > 0 && WORT.test(md[x - 1]))
            x--;
        while (y < md.length && WORT.test(md[y]))
            y++;
        if (x < y) {
            const r = umschalte(md, x, y, z);
            const vers = r.neu.length - (y - x);
            return Object.assign(r, { a: a + (vers > 0 ? n : -n), b: a + (vers > 0 ? n : -n) });
        }
    }
    if (md.slice(a - n, a) === z && md.slice(b, b + n) === z && !(n === 1 && (md[a - n - 1] === z || md[b + n] === z && md[a - n - 1] !== z)))
        return { von: a - n, bis: b + n, neu: md.slice(a, b), a: a - n, b: b - n };
    const t = md.slice(a, b);
    if (t.length >= 2 * n && t.startsWith(z) && t.endsWith(z))
        return { von: a, bis: b, neu: t.slice(n, -n), a: a, b: b - 2 * n };
    // Leerzeichen am Rand bleiben draußen (sonst wäre es kein gültiges Markdown)
    const vorn = /^\s*/.exec(t)[0].length, hinten = /\s*$/.exec(t.slice(vorn))[0].length;
    const kern = t.slice(vorn, t.length - hinten);
    return { von: a, bis: b, neu: t.slice(0, vorn) + z + kern + z + t.slice(t.length - hinten), a: a + vorn + n, b: a + vorn + n + kern.length };
}

// Link um die Auswahl: [Text](|) – der Cursor steht dann in der Adresse.
function verlinke(md, a, b) {
    if (a > b)
        [a, b] = [b, a];
    const t = md.slice(a, b);
    if (/^https?:\/\/\S+$/.test(t))
        return { von: a, bis: b, neu: "[](" + t + ")", a: a + 1, b: a + 1 };
    return { von: a, bis: b, neu: "[" + t + "]()", a: a + t.length + 3, b: a + t.length + 3 };
}

const VORLAUF = /^(\s*)(#{1,6}\s+|[-*+]\s+\[[ xX]\]\s*|[-*+]\s+|\d{1,9}[.)]\s+|>\s?)?/;

// Art der Zeilen a..b setzen: absatz, titel1–3, punkt, nummer, aufgabe, zitat. Haben schon alle
// diese Art, wird es wieder Text. Die Auswahl bleibt auf demselben Text.
function setzeArt(md, a, b, art) {
    if (a > b)
        [a, b] = [b, a];
    const von = md.lastIndexOf("\n", a - 1) + 1;
    let bis = md.indexOf("\n", b);
    if (bis < 0)
        bis = md.length;
    const zeilen = md.slice(von, bis).split("\n");
    const ist = s => {
        const m = VORLAUF.exec(s), v = m[2] || "";
        if (/^#/.test(v))
            return "titel" + v.trim().length;
        if (/\[/.test(v))
            return "aufgabe";
        if (/^[-*+]/.test(v))
            return "punkt";
        if (/^\d/.test(v))
            return "nummer";
        if (/^>/.test(v))
            return "zitat";
        return "absatz";
    };
    const alle = zeilen.every(s => ist(s) === art);
    const ziel = alle ? "absatz" : art;
    let n = 0, posAlt = von, posNeu = von, da = 0, db = 0;
    const neu = zeilen.map(s => {
        const m = VORLAUF.exec(s);
        const einzug = /^(titel|zitat|absatz)/.test(ziel) ? "" : m[1];
        const rest = s.slice(m[0].length);
        const v = { absatz: "", titel1: "# ", titel2: "## ", titel3: "### ", punkt: "- ", aufgabe: "- [ ] ", zitat: "> " }[ziel] ?? (++n) + ". ";
        const z = (rest === "" && ziel === "absatz") ? "" : einzug + v + rest;
        // Auswahl mitziehen
        const altKopf = m[0].length, neuKopf = einzug.length + v.length;
        if (a >= posAlt && a <= posAlt + s.length)
            da = posNeu + Math.max(neuKopf, a - posAlt - altKopf + neuKopf) - a;
        if (b >= posAlt && b <= posAlt + s.length)
            db = posNeu + Math.max(neuKopf, b - posAlt - altKopf + neuKopf) - b;
        posAlt += s.length + 1;
        posNeu += z.length + 1;
        return z;
    }).join("\n");
    return { von: von, bis: bis, neu: neu, a: a + da, b: b + db };
}

// Codeblock um die Zeilen a..b
function codeblock(md, a, b) {
    if (a > b)
        [a, b] = [b, a];
    const von = md.lastIndexOf("\n", a - 1) + 1;
    let bis = md.indexOf("\n", b);
    if (bis < 0)
        bis = md.length;
    const t = md.slice(von, bis);
    return { von: von, bis: bis, neu: "```\n" + t + "\n```", a: von + 4 + (t === "" ? 0 : t.length), b: von + 4 + t.length };
}

// Einrücken (Tab) / Ausrücken (Umschalt+Tab) aller Zeilen von a bis b, die Listen sind.
function einruecken(md, a, b, raus) {
    if (a > b)
        [a, b] = [b, a];
    const von = md.lastIndexOf("\n", a - 1) + 1;
    let bis = md.indexOf("\n", b);
    if (bis < 0)
        bis = md.length;
    const zeilen = md.slice(von, bis).split("\n");
    let pos = von, schub = 0, da = null, db = null;
    const neu = zeilen.map(s => {
        let z = s;
        if (/^\s*([-*+]|\d{1,9}[.)])\s/.test(s))
            z = raus ? s.replace(/^( {1,2}|\t)/, "") : "  " + s;
        const d = z.length - s.length, ende = pos + s.length;
        // Stellen in dieser Zeile rücken mit, höchstens bis an den Zeilenanfang
        if (da === null && a <= ende)
            da = Math.max(pos + schub, a + schub + d);
        if (db === null && b <= ende)
            db = Math.max(pos + schub, b + schub + d);
        schub += d;
        pos = ende + 1;
        return z;
    }).join("\n");
    if (neu === md.slice(von, bis))
        return null;
    return { von: von, bis: bis, neu: neu, a: da, b: db };
}

// Block per Tastatur verschieben (Alt+↑/↓): die Zeilen der Auswahl, bei einem Listenpunkt samt
// seinen eingerückten Unterpunkten.
function verschiebe(md, a, b, runter) {
    if (a > b)
        [a, b] = [b, a];
    const z = md.split("\n"), anf = anfaenge(md);
    let i = zeileVon(anf, a), j = zeileVon(anf, b);
    const einzug = s => /^\s*/.exec(s)[0].replace(/\t/g, "    ").length;
    const liste = s => /^\s*([-*+]|\d{1,9}[.)])\s/.test(s);
    if (i === j && liste(z[i]))
        while (j + 1 < z.length && z[j + 1].trim() !== "" && einzug(z[j + 1]) > einzug(z[i]))
            j++;
    if (runter ? j + 1 >= z.length : i === 0)
        return null;
    const block = z.slice(i, j + 1);
    let k = runter ? j + 1 : i - 1;
    // Über einen ganzen Nachbar-Punkt samt Unterpunkten springen
    let nachbar = [k, k];
    if (runter && liste(z[k]))
        while (nachbar[1] + 1 < z.length && z[nachbar[1] + 1].trim() !== "" && einzug(z[nachbar[1] + 1]) > einzug(z[k]))
            nachbar[1]++;
    if (!runter)
        while (nachbar[0] > 0 && liste(z[nachbar[0]]) && einzug(z[nachbar[0]]) > einzug(z[i]) && z[nachbar[0] - 1].trim() !== "")
            nachbar[0]--;
    const anderer = z.slice(nachbar[0], nachbar[1] + 1);
    const von = anf[Math.min(i, nachbar[0])];
    const endZeile = Math.max(j, nachbar[1]);
    const bis = anf[endZeile] + z[endZeile].length;
    const neu = (runter ? anderer.concat(block) : block.concat(anderer)).join("\n");
    const schieb = runter ? anderer.join("\n").length + 1 : -(anderer.join("\n").length + 1);
    return { von: von, bis: bis, neu: neu, a: a + schieb, b: b + schieb };
}

// Aufgabe an Stelle (Zeichen im Kästchen) umschalten
function haken(md, stelle) {
    const c = md[stelle];
    return { von: stelle, bis: stelle + 1, neu: c === " " ? "x" : " " };
}

// Tabelle, in der Zeile i steht, sauber ausrichten. → Änderung oder null
function ordneTabelle(md, info, i) {
    const istT = x => x && (x.art === "tabelle" || x.art === "trenn");
    if (!istT(info[i]))
        return null;
    let a = i, b = i;
    while (a > 0 && istT(info[a - 1]))
        a--;
    while (b + 1 < info.length && istT(info[b + 1]))
        b++;
    const z = md.split("\n"), anf = anfaenge(md);
    const zellen = z.slice(a, b + 1).map(s => {
        let t = s.trim();
        if (t.startsWith("|"))
            t = t.slice(1);
        if (t.endsWith("|") && !t.endsWith("\\|"))
            t = t.slice(0, -1);
        const r = [];
        let c = "";
        for (let k = 0; k < t.length; k++) {
            if (t[k] === "\\" && t[k + 1] === "|") {
                c += "\\|";
                k++;
            } else if (t[k] === "|") {
                r.push(c.trim());
                c = "";
            } else
                c += t[k];
        }
        r.push(c.trim());
        return r;
    });
    const spalten = Math.max(...zellen.map(r => r.length));
    const breite = [];
    for (let k = 0; k < spalten; k++)
        breite.push(Math.max(3, ...zellen.map((r, n) => info[a + n].art === "trenn" ? 3 : (r[k] || "").length)));
    const neu = zellen.map((r, n) => "| " + breite.map((w, k) => {
            const c = r[k] || "";
            if (info[a + n].art === "trenn") {
                const l = c.startsWith(":"), rr = c.endsWith(":") && c.length > 1;
                return (l ? ":" : "-") + "-".repeat(w - 2) + (rr ? ":" : "-");
            }
            return c + " ".repeat(w - c.length);
        }).join(" | ") + " |").join("\n");
    const von = anf[a], bis = anf[b] + z[b].length;
    return neu === md.slice(von, bis) ? null : { von: von, bis: bis, neu: neu };
}

function neueTabelle(de) {
    return de ? "| Spalte 1 | Spalte 2 |\n| -------- | -------- |\n|          |          |" : "| Column 1 | Column 2 |\n| -------- | -------- |\n|          |          |";
}

// --- Überblick ---
// Gliederung: [{ ebene, text, pos }]
function gliederung(md, info) {
    const z = String(md).split("\n"), l = [];
    let pos = 0;
    for (let i = 0; i < z.length; i++) {
        if (info[i] && info[i].art === "titel")
            l.push({ ebene: info[i].ebene, text: z[i].slice(info[i].marke).replace(/\s#+\s*$/, "").replace(/\[\[([^\]|]*)\|?([^\]]*)\]\]/g, (_, a, b) => b || a).replace(/\[([^\]]*)\]\([^)]*\)/g, "$1").replace(/[*_~`=]/g, "").trim(), pos: pos });
        pos += z[i].length + 1;
    }
    return l;
}

// Fundstellen (ohne Groß/klein) → [Anfang …], höchstens 2000
function fundstellen(md, frage) {
    if (!frage)
        return [];
    const t = String(md).toLowerCase(), f = String(frage).toLowerCase(), l = [];
    for (let i = t.indexOf(f); i >= 0 && l.length < 2000; i = t.indexOf(f, i + f.length))
        l.push(i);
    return l;
}
// Alle ersetzen → neuer Text
function ersetzeAlle(md, frage, durch) {
    const l = fundstellen(md, frage);
    let aus = "", i = 0;
    for (const p of l) {
        aus += md.slice(i, p) + durch;
        i = p + frage.length;
    }
    return { text: aus + md.slice(i), anzahl: l.length };
}

// Wörter ohne Markdown-Zeichen
function woerter(t) {
    let n = 0;
    for (const w of String(t).split(/\s+/))
        if (/[0-9A-Za-z\u00C0-\u024F\u0370-\u03FF\u0400-\u04FF\u0590-\u06FF\u3040-\u9FFF]/.test(w) && !/^(#+|[-*+]|\d+[.)]|>|\[[ xX]?\]|\|)$/.test(w))
            n++;
    return n;
}

// --- Befehlsmenü („/“) und Vorlagen ---
function befehle() {
    return [
        { id: "absatz", symbol: "notes", de: "Text", en: "Text", such: "text absatz paragraph normal" },
        { id: "titel1", symbol: "format_h1", de: "Überschrift 1", en: "Heading 1", such: "h1 titel ueberschrift heading" },
        { id: "titel2", symbol: "format_h2", de: "Überschrift 2", en: "Heading 2", such: "h2 titel ueberschrift heading" },
        { id: "titel3", symbol: "format_h3", de: "Überschrift 3", en: "Heading 3", such: "h3 titel ueberschrift heading" },
        { id: "punkt", symbol: "format_list_bulleted", de: "Liste", en: "Bulleted list", such: "liste aufzaehlung bullet list ul" },
        { id: "nummer", symbol: "format_list_numbered", de: "Nummerierte Liste", en: "Numbered list", such: "nummer zahlen numbered ol" },
        { id: "aufgabe", symbol: "checklist", de: "Checkliste", en: "Checklist", such: "aufgabe todo checkliste task" },
        { id: "zitat", symbol: "format_quote", de: "Zitat", en: "Quote", such: "zitat quote" },
        { id: "code", symbol: "code_blocks", de: "Code", en: "Code", such: "code quelltext snippet" },
        { id: "tabelle", symbol: "table", de: "Tabelle", en: "Table", such: "tabelle table" },
        { id: "linie", symbol: "horizontal_rule", de: "Trennlinie", en: "Divider", such: "linie trenner divider hr" },
        { id: "bild", symbol: "image", de: "Bild …", en: "Image …", such: "bild foto image picture" },
        { id: "verweis", symbol: "link", de: "Verweis auf Notiz", en: "Link to note", such: "verweis link notiz wiki" },
        { id: "datum", symbol: "today", de: "Datum von heute", en: "Today's date", such: "datum heute date today" },
        { id: "vorlage:besprechung", symbol: "groups", de: "Vorlage: Besprechung", en: "Template: Meeting", such: "vorlage besprechung meeting template" },
        { id: "vorlage:tagebuch", symbol: "auto_stories", de: "Vorlage: Tagebuch", en: "Template: Journal", such: "vorlage tagebuch journal template" },
        { id: "vorlage:aufgaben", symbol: "task_alt", de: "Vorlage: Aufgaben", en: "Template: Tasks", such: "vorlage aufgaben tasks todo template" }
    ];
}
function filtere(liste, frage, de) {
    const f = String(frage).toLowerCase().replace(/ä/g, "ae").replace(/ö/g, "oe").replace(/ü/g, "ue").replace(/ß/g, "ss");
    if (f === "")
        return liste;
    return liste.filter(b => (b[de ? "de" : "en"].toLowerCase().replace(/ä/g, "ae").replace(/ö/g, "oe").replace(/ü/g, "ue").replace(/ß/g, "ss") + " " + b.such).includes(f));
}

function datumText(d, de) {
    const z = n => String(n).padStart(2, "0");
    return de ? z(d.getDate()) + "." + z(d.getMonth() + 1) + "." + d.getFullYear() : d.getFullYear() + "-" + z(d.getMonth() + 1) + "-" + z(d.getDate());
}
// Erste Stelle zum Ausfüllen in einer Vorlage: Ende der ersten Zeile, die mit einem Leerzeichen endet
function ersteLuecke(t) {
    const m = /[^\n]* \n|[^\n]* $/.exec(t);
    return m ? m.index + m[0].replace(/\n$/, "").length : t.length;
}
function vorlage(name, de, d) {
    const tage = de ? ["Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag"] : ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
    const heute = datumText(d, de);
    if (name === "besprechung")
        return de ? "# Besprechung " + heute + "\n\n**Dabei:** \n\n## Themen\n- \n\n## Beschlüsse\n- \n\n## Aufgaben\n- [ ] " : "# Meeting " + heute + "\n\n**Attendees:** \n\n## Topics\n- \n\n## Decisions\n- \n\n## Action items\n- [ ] ";
    if (name === "tagebuch")
        return de ? "# " + tage[d.getDay()] + ", " + heute + "\n\n## Heute war gut\n- \n\n## Gelernt\n- \n\n## Morgen\n- [ ] " : "# " + tage[d.getDay()] + ", " + heute + "\n\n## Good things today\n- \n\n## Learned\n- \n\n## Tomorrow\n- [ ] ";
    if (name === "aufgaben")
        return de ? "# Aufgaben\n\n## Heute\n- [ ] \n\n## Diese Woche\n- [ ] \n\n## Irgendwann\n- [ ] " : "# Tasks\n\n## Today\n- [ ] \n\n## This week\n- [ ] \n\n## Someday\n- [ ] ";
    return "";
}

// Deko über/unter der Schreibfläche: Punkte, Kästchen, Nummern, Zitat-Balken, Code- und Tabellen-
// Hintergrund, Trennlinien, Bilder. Nach Zeilen, damit sich die Liste beim Tippen nicht ändert.
// → [{ art, zeile, bisZeile, marke, ebene, an, stelle (im Text der Zeile), text, ziel }]
function deko(info) {
    const l = [];
    for (let i = 0; i < info.length; i++) {
        const x = info[i], a = x.art;
        if (a === "punkt" || a === "nummer" || a === "aufgabe")
            l.push({ art: a, zeile: i, bisZeile: i, marke: x.marke, ebene: x.ebene, an: !!x.an, stelle: x.stelle || 0, text: x.nummer || "", ziel: "" });
        else if (a === "linie" || a === "bild")
            l.push({ art: a, zeile: i, bisZeile: i, marke: 0, ebene: 0, an: false, stelle: 0, text: "", ziel: x.ziel || "" });
        else if (a === "zitat" || a === "code" || a === "zaun" || a === "tabelle" || a === "trenn") {
            const gruppe = a === "zaun" || a === "code" ? "code" : a === "trenn" ? "tabelle" : a;
            const vorher = l[l.length - 1];
            if (vorher && vorher.art === gruppe && vorher.bisZeile === i - 1 && !(gruppe === "code" && vorher.zu))
                vorher.bisZeile = i;
            else
                l.push({ art: gruppe, zeile: i, bisZeile: i, marke: 0, ebene: 0, an: false, stelle: 0, text: "", ziel: "", rohr: x.rohr || [] });
            if (a === "zaun" && x.ende)
                l[l.length - 1].zu = true;
        }
    }
    return l;
}
