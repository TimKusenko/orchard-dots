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
// Aufklapp-Blöcke sind HTML, das auch andere Markdown-Programme kennen:
//   <details open>            art „klapp“ (offen: ja/nein), versteckt
//   <summary>Titel</summary>  art „klappkopf“ (marke = Ende von „<summary>“, ende = Anfang von „</summary>“)
//   … Inhalt …               jede Zeile wie sonst, dazu klapp (Tiefe) und zu (zugeklappt: versteckt)
//   </details>                art „klappende“, versteckt
const KLAPP = /^\s*<details(\s+open)?\s*>\s*$/i;
const KLAPPKOPF = /^(\s*<summary>)(.*?)(<\/summary>)\s*$/i;
const KLAPPENDE = /^\s*<\/details>\s*$/i;
function analysiere(md) {
    const z = String(md).split("\n"), aus = [];
    let zaun = null, kopfEnde = -1;
    const stapel = []; // offene Aufklapp-Blöcke: { offen }
    const mit = (x, tiefe, zu) => {
        if (tiefe > 0)
            x.klapp = tiefe;
        if (zu)
            x.zu = true;
        return x;
    };
    const zuGerade = () => stapel.some(k => !k.offen);
    if (z[0] === "---") {
        const e = z.indexOf("---", 1);
        if (e > 0)
            kopfEnde = e;
    }
    for (let i = 0; i < z.length; i++) {
        const s = z[i];
        let m;
        if (i <= kopfEnde) {
            // Kopfdaten (Symbol, Titelbild, Eigenschaften) zeigt die Seite oben als Eigenschaften; im Text versteckt
            aus.push({ art: "kopf", zu: true });
            continue;
        }
        if (zaun) {
            if (zaun.test(s)) {
                aus.push(mit({ art: "zaun", ende: true }, stapel.length, zuGerade()));
                zaun = null;
            } else
                aus.push(mit({ art: "code" }, stapel.length, zuGerade()));
            continue;
        }
        if ((m = /^\s{0,3}(`{3,}|~{3,})(.*)$/.exec(s)) && !(m[1][0] === "`" && m[2].includes("`"))) {
            zaun = new RegExp("^\\s{0,3}" + (m[1][0] === "`" ? "`" : "~") + "{" + m[1].length + ",}\\s*$");
            aus.push(mit({ art: "zaun", sprache: m[2].trim() }, stapel.length, zuGerade()));
            continue;
        }
        if ((m = KLAPP.exec(s))) {
            aus.push(mit({ art: "klapp", offen: !!m[1] }, stapel.length, zuGerade()));
            stapel.push({ offen: !!m[1] });
            continue;
        }
        if (stapel.length > 0 && aus[i - 1] && aus[i - 1].art === "klapp" && (m = KLAPPKOPF.exec(s))) {
            const k = stapel.pop();
            aus.push(mit({ art: "klappkopf", offen: k.offen, marke: m[1].length, ende: m[1].length + m[2].length, leer: m[2].trim() === "" }, stapel.length, zuGerade()));
            stapel.push(k);
            continue;
        }
        if (stapel.length > 0 && KLAPPENDE.test(s)) {
            const k = stapel.pop();
            aus.push(mit({ art: "klappende" }, stapel.length, zuGerade() || !k.offen));
            continue;
        }
        aus.push(mit(zeileArt(s), stapel.length, zuGerade()));
    }
    for (let i = 0; i + 1 < aus.length; i++)
        if (aus[i].art === "tabelle" && aus[i + 1].art === "trenn")
            aus[i].kopf = true;
    // Hinweis-Kasten („> [!info] Titel“ wie in Obsidian): die folgenden Zitatzeilen gehören dazu
    for (let i = 0; i < aus.length; i++) {
        if (aus[i].art !== "callout")
            continue;
        let j = i;
        while (j + 1 < aus.length && aus[j + 1].art === "zitat" && !aus[j + 1].zu) {
            aus[j + 1] = Object.assign({}, aus[j + 1], { art: "callout", typ: aus[i].typ });
            j++;
        }
        aus[j] = Object.assign({}, aus[j], { letzte: true });
        i = j;
    }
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
    // Eine Zeile, die nur ein Link auf eine Datei neben der Notiz ist: Anhang (als Karte gezeigt)
    if ((m = /^(\s*\[)([^\]\n]+)(\]\(<?([^)<>]+?)>?\))\s*$/.exec(s)) && istDatei(m[4]))
        return { art: "datei", ziel: m[4].trim(), marke: m[1].length, ende: m[1].length + m[2].length };
    if ((m = /^(\s*)([-*+])(\s+)\[([ xX])\](\s+|$)/.exec(s)))
        return { art: "aufgabe", ebene: tiefe(m[1]), marke: m[0].length, an: m[4] !== " ", stelle: m[1].length + m[2].length + m[3].length + 1 };
    if ((m = /^(\s*)([-*+])(\s+)/.exec(s)))
        return { art: "punkt", ebene: tiefe(m[1]), marke: m[0].length };
    if ((m = /^(\s*)(\d{1,9}[.)])(\s+)/.exec(s)))
        return { art: "nummer", ebene: tiefe(m[1]), marke: m[0].length, nummer: m[2] };
    if ((m = /^\s{0,3}>\s?\[!([A-Za-z]+)\][+-]?\s?/.exec(s)))
        return { art: "callout", typ: m[1].toLowerCase(), erste: true, marke: m[0].length };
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
// Ziel eines Links: eine Datei neben der Notiz (kein Netz, keine andere Notiz, kein Anker)?
function istDatei(ziel) {
    const z = String(ziel).trim();
    if (z === "" || z.startsWith("#") || /\.(md|markdown)$/i.test(z))
        return false;
    if (/^file:\/\//i.test(z))
        return true;
    return !/^[a-z][a-z0-9+.-]*:/i.test(z) && /\.[A-Za-z0-9]{1,8}$/.test(z);
}

// Nach einer Änderung innerhalb von Zeile i: nur diese Zeile neu erkennen, wenn kein Zusammenhang
// betroffen ist (Codezaun, Kopfdaten). → neue Liste oder null (dann alles neu erkennen)
function aendereZeile(info, md, anf, i) {
    const alt = info[i];
    if (!alt || alt.art === "code" || alt.art === "zaun" || alt.art === "kopf" || /^klapp/.test(alt.art))
        return null;
    const ende = i + 1 < anf.length ? anf[i + 1] - 1 : md.length;
    const s = md.slice(anf[i], ende);
    if (/^\s{0,3}(`{3,}|~{3,})/.test(s) || (i === 0 && s === "---") || /^\s*<\/?(details|summary)\b/i.test(s))
        return null;
    if (alt.art === "callout" || (/^\s{0,3}>/.test(s) && (info[i - 1]?.art === "callout" || info[i + 1]?.art === "callout" || s.indexOf("[!") >= 0)))
        return null;
    const l = info.slice();
    l[i] = zeileArt(s);
    if (alt.klapp) {
        l[i].klapp = alt.klapp;
        if (alt.zu)
            l[i].zu = true;
    }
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
    const abstand = f.abstand || 1; // Einstellung „Zeilenabstand“ (eng 0.9, normal 1, luftig 1.15)
    // Zugeklappt oder versteckte Zeile eines Aufklapp-Blocks: kaum 1 px hoch
    if (info.zu || a === "klapp" || a === "klappende")
        return s + "font-size:0.1pt;line-height:100%;";
    s += "line-height:" + Math.round((a === "titel" ? 115 : a === "code" || a === "zaun" || a === "tabelle" || a === "trenn" || a === "kopf" ? 125 : 132) * (a === "titel" ? 1 : abstand)) + "%;";
    let links = 26 * (info.klapp || 0);
    if (a === "titel")
        s += "margin-top:" + Math.round([0, 18, 14, 10, 8, 6, 6][info.ebene] * abstand) + "px;margin-bottom:" + [0, 6, 4, 2, 2, 2, 2][info.ebene] + "px;";
    else if (a === "punkt" || a === "aufgabe" || a === "nummer")
        links += 28 * (info.ebene + 1);
    else if (a === "zitat")
        links += 22;
    else if (a === "callout")
        links += 46, s += "margin-right:16px;" + (info.erste ? "margin-top:10px;" : "") + (info.letzte ? "margin-bottom:12px;" : "");
    else if (a === "code" || a === "zaun")
        s += "margin-right:16px;", links += 16;
    else if (a === "tabelle" || a === "trenn")
        links += 10;
    else if (a === "bild")
        s += "margin-bottom:" + Math.round(((f.bildH || {})[info.ziel] || 200) + 12) + "px;";
    else if (a === "klappkopf")
        links += 26, s += "margin-top:2px;margin-bottom:2px;";
    else if (a === "datei")
        links += 38, s += "margin-top:8px;margin-bottom:8px;";
    if (links > 0)
        s += "margin-left:" + links + "px;";
    return s;
}

// Versteckter Vorlauf („- “, „- [ ] “, „> “ …). Steht dahinter nichts, behält das letzte Zeichen seine
// normale Größe (nur durchsichtig): sonst fiele die leere Zeile auf kaum 1 px zusammen
function vorlauf(s, marke) {
    if (s.length > marke || marke < 1)
        return span(VERSTECKT, s.slice(0, marke));
    return span(VERSTECKT, s.slice(0, marke - 1)) + span("color:transparent;", s.slice(marke - 1, marke));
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
        // Unterstrichen, Farbe und farbiger Marker als schlichtes HTML (das kennen auch andere Programme).
        // Die Tags bleiben immer versteckt, der Cursor springt über sie (schnapp).
        if (c === "<") {
            const t = htmlAuf(s.slice(i, Math.min(bis, i + 60)));
            if (t) {
                const zu = s.indexOf(t.zu, i + t.auf);
                if (zu > i + t.auf && zu + t.zu.length <= bis) {
                    aus.push({ art: t.art, von: i, bis: zu + t.zu.length, marken: [[i, i + t.auf], [zu, zu + t.zu.length]], inhalt: [i + t.auf, zu], farbe: t.farbe, html: true });
                    i = zu + t.zu.length;
                    continue;
                }
            }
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
        if (c === "@" && (i === 0 || /[\s(]/.test(s[i - 1]))) {
            const m = /^@(\d{1,2}\.\d{1,2}\.\d{4}|\d{4}-\d{2}-\d{2})(?![\w.-])/.exec(s.slice(i, bis));
            if (m) {
                aus.push({ art: "datum", von: i, bis: i + m[0].length, marken: [[i, i + 1]], inhalt: [i + 1, i + m[0].length] });
                i += m[0].length;
                continue;
            }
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

// Öffnendes Inline-Tag am Anfang von t → { art, auf (Länge), zu (schließendes Tag), farbe } oder null
function htmlAuf(t) {
    let m;
    if ((m = /^<(u|ins)>/.exec(t)))
        return { art: "unter", auf: m[0].length, zu: "</" + m[1] + ">", farbe: "" };
    if ((m = /^<span style="color:\s*(#[0-9a-fA-F]{6})">/.exec(t)))
        return { art: "farbe", auf: m[0].length, zu: "</span>", farbe: m[1].toLowerCase() };
    if ((m = /^<mark(?: style="background(?:-color)?:\s*(#[0-9a-fA-F]{6})")?>/.exec(t)))
        return { art: "mark", auf: m[0].length, zu: "</mark>", farbe: (m[1] || "").toLowerCase() };
    return null;
}
// Feste Farben für Text und Marker (in der Datei steht der Farbwert, damit andere Programme ihn zeigen)
function farben() {
    return [
        { id: "rot", wert: "#e5484d", de: "Rot", en: "Red" },
        { id: "orange", wert: "#f76b15", de: "Orange", en: "Orange" },
        { id: "gelb", wert: "#d6a10b", de: "Gelb", en: "Yellow" },
        { id: "gruen", wert: "#30a46c", de: "Grün", en: "Green" },
        { id: "blau", wert: "#3e7bfa", de: "Blau", en: "Blue" },
        { id: "lila", wert: "#8e4ec6", de: "Lila", en: "Purple" },
        { id: "grau", wert: "#8b8d98", de: "Grau", en: "Grey" }
    ];
}

function stilVon(art, f, e) {
    switch (art) {
    case "unter":
        return "text-decoration:underline;";
    case "farbe":
        return "color:" + e.farbe + ";";
    case "fett":
        return "font-weight:700;";
    case "kursiv":
        return "font-style:italic;";
    case "durch":
        return "text-decoration:line-through;color:" + f.leise + ";";
    case "mark":
        return "background-color:" + (e && e.farbe ? "#55" + e.farbe.slice(1) : f.mark) + ";";
    case "code":
        return "font-family:'" + f.fest + "';background-color:" + f.code + ";";
    case "link":
    case "url":
        return "color:" + f.akzent + ";text-decoration:underline;";
    case "wiki":
    case "tag":
        return "color:" + f.akzent + ";";
    case "datum": // Datum-Chip: leicht hinterlegt, in Akzentfarbe
        return "color:" + f.akzent + ";background-color:" + (f.chip || f.code) + ";font-weight:500;";
    }
    return "";
}

// Teil s[von,bis) mit Grundstil; abs = Stelle von s[0] im ganzen Text; cursor = Stelle oder -1.
// aktiv sammelt die Anfänge der Elemente, in denen der Cursor steht.
function innen(s, von, bis, abs, cursor, grund, f, aktiv) {
    let aus = "", i = von;
    for (const e of elemente(s, von, bis)) {
        aus += span(grund, s.slice(i, e.von));
        const an = !e.html && cursor >= abs + e.von && cursor <= abs + e.bis;
        if (an)
            aktiv.push(abs + e.von);
        const stil = grund + stilVon(e.art, f, e);
        const marke = an ? grund + "color:" + f.leise + ";" : grund + VERSTECKT;
        let j = e.von;
        for (const m of e.marken) {
            if (m[0] > j)
                aus += e.art === "code" || e.art === "url" || e.art === "tag" ? span(stil, s.slice(j, m[0])) : innen(s, j, m[0], abs, cursor, stil, f, aktiv);
            aus += span(marke, s.slice(m[0], m[1]));
            j = m[1];
        }
        if (j < e.bis)
            aus += e.art === "code" || e.art === "url" || e.art === "tag" || e.art === "wiki" || e.art === "datum" ? span(stil, s.slice(j, e.bis)) : innen(s, j, e.bis, abs, cursor, stil, f, aktiv);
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
    if (info.zu)
        return { html: span(VERSTECKT, s), aktiv: "" };
    switch (info.art) {
    case "leer":
        break;
    case "klapp":
    case "klappende":
        if (hier)
            aktiv.push("k");
        h = span(hier ? fest + klein + "color:" + f.leise + ";" : VERSTECKT, s);
        break;
    case "klappkopf":
        h = span(VERSTECKT, s.slice(0, info.marke)) + innen(s, info.marke, info.ende, abs, cursor, "font-weight:600;", f, aktiv) + span(VERSTECKT, s.slice(info.ende));
        break;
    case "datei":
        h = span(VERSTECKT, s.slice(0, info.marke)) + innen(s, info.marke, info.ende, abs, cursor, "font-weight:500;", f, aktiv) + span(VERSTECKT, s.slice(info.ende));
        break;
    case "kopf":
        h = span(fest + klein + "color:" + f.leise + ";", s);
        break;
    case "zaun":
        if (hier)
            aktiv.push("z");
        // Der öffnende Zaun ist die Kopfzeile des Codeblocks (Sprache und Kopieren zeigt die Deko)
        h = span(hier ? fest + klein + "color:" + f.leise + ";" : (info.ende ? "font-size:6px;" : "font-size:13px;") + "color:transparent;", s);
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
        h = vorlauf(s, info.marke) + innen(s, info.marke, s.length, abs, cursor, info.art === "zitat" ? "color:" + f.leise + ";" : "", f, aktiv);
        break;
    case "callout":
        h = vorlauf(s, info.marke) + innen(s, info.marke, s.length, abs, cursor, info.erste ? "font-weight:600;" : "", f, aktiv);
        break;
    case "aufgabe":
        h = vorlauf(s, info.marke) + innen(s, info.marke, s.length, abs, cursor, info.an ? "color:" + f.leise + ";text-decoration:line-through;" : "", f, aktiv);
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
// Ebenso übersprungen: zugeklappte Zeilen, die Tags eines Aufklapp-Blocks und Inline-HTML-Tags.
function verborgen(x) {
    return !!x && (x.zu === true || x.art === "klapp" || x.art === "klappende");
}
function schnapp(md, info, anf, alt, neu) {
    let p = neu;
    for (let runde = 0; runde < 4; runde++) {
        const q = schnapp1(md, info, anf, alt, p);
        if (q === p)
            break;
        p = q;
    }
    return p;
}
function schnapp1(md, info, anf, alt, neu) {
    const i = zeileVon(anf, neu), x = info[i];
    if (!x)
        return neu;
    const ls = anf[i];
    if (verborgen(x)) {
        const runter = neu >= alt;
        for (const r of runter ? [1, -1] : [-1, 1])
            for (let j = i + r; j >= 0 && j < info.length; j += r)
                if (!verborgen(info[j]))
                    return r > 0 ? anf[j] : (j + 1 < anf.length ? anf[j + 1] - 1 : md.length);
        return neu;
    }
    if (x.art === "klappkopf" || x.art === "datei") {
        const a = ls + x.marke, e = ls + x.ende;
        if (neu < a)
            return alt === a && neu === a - 1 && ls > 0 ? ls - 1 : a;
        if (neu > e)
            return alt === e && neu === e + 1 && i + 1 < anf.length ? anf[i + 1] : e;
        return neu;
    }
    if (x.marke && x.art !== "titel") {
        const ende = ls + x.marke;
        if (neu >= ls && neu < ende)
            return alt === ende && neu === ende - 1 && ls > 0 ? ls - 1 : ende;
    }
    // Inline-HTML-Tags (<u>, Farbe, Marker) haben keine Breite: nicht hineinsetzen
    const le = i + 1 < anf.length ? anf[i + 1] - 1 : md.length;
    if (md.indexOf("<", ls) >= 0 && md.indexOf("<", ls) < le) {
        const s = md.slice(ls, le);
        for (const e of elemente(s))
            if (e.html)
                for (const m of e.marken)
                    if (neu > ls + m[0] && neu < ls + m[1])
                        return neu > alt ? ls + m[1] : ls + m[0];
    }
    return neu;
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

// Unterstrichen (oder ein anderes Tag-Paar) um die Auswahl; ohne Auswahl um das Wort am Cursor.
function umschalteTag(md, a, b, auf, zu) {
    if (a > b)
        [a, b] = [b, a];
    if (a === b) {
        let x = a, y = a;
        while (x > 0 && WORT.test(md[x - 1]))
            x--;
        while (y < md.length && WORT.test(md[y]))
            y++;
        if (x < y) {
            const r = umschalteTag(md, x, y, auf, zu);
            const rein = r.neu.length > y - x;
            return Object.assign(r, { a: a + (rein ? auf.length : -auf.length), b: a + (rein ? auf.length : -auf.length) });
        }
        return { von: a, bis: a, neu: auf + zu, a: a + auf.length, b: a + auf.length };
    }
    if (md.slice(a - auf.length, a) === auf && md.slice(b, b + zu.length) === zu)
        return { von: a - auf.length, bis: b + zu.length, neu: md.slice(a, b), a: a - auf.length, b: b - auf.length };
    const t = md.slice(a, b);
    if (t.startsWith(auf) && t.endsWith(zu) && t.length >= auf.length + zu.length)
        return { von: a, bis: b, neu: t.slice(auf.length, t.length - zu.length), a: a, b: b - auf.length - zu.length };
    const vorn = /^\s*/.exec(t)[0].length, hinten = /\s*$/.exec(t.slice(vorn))[0].length;
    const kern = t.slice(vorn, t.length - hinten);
    return { von: a, bis: b, neu: t.slice(0, vorn) + auf + kern + zu + t.slice(t.length - hinten), a: a + vorn + auf.length, b: a + vorn + auf.length + kern.length };
}

// Textfarbe (art „farbe“) oder Marker (art „mark“) für die Auswahl; wert "" nimmt sie weg.
// Liegt die Auswahl genau in einem solchen Tag, wird nur dessen Farbe getauscht.
function faerbe(md, a, b, art, wert) {
    if (a > b)
        [a, b] = [b, a];
    const zuT = art === "farbe" ? "</span>" : "</mark>";
    const auf = w => art === "farbe" ? '<span style="color:' + w + '">' : w === "" ? "<mark>" : '<mark style="background:' + w + '">';
    const muster = art === "farbe" ? /<span style="color:\s*#[0-9a-fA-F]{6}">$/ : /<mark(?: style="background(?:-color)?:\s*#[0-9a-fA-F]{6}")?>$/;
    const vorher = md.slice(Math.max(0, a - 60), a), m = muster.exec(vorher);
    if (m && md.slice(b, b + zuT.length) === zuT) {
        const von = a - m[0].length;
        if (wert === "")
            return { von: von, bis: b + zuT.length, neu: md.slice(a, b), a: von, b: von + b - a };
        return { von: von, bis: a, neu: auf(wert), a: von + auf(wert).length, b: von + auf(wert).length + b - a };
    }
    if (a === b)
        return null;
    // Farben innerhalb der Auswahl gehen in der neuen auf
    const weg = art === "farbe" ? /<span style="color:\s*#[0-9a-fA-F]{6}">|<\/span>/g : /<mark(?: style="background(?:-color)?:\s*#[0-9a-fA-F]{6}")?>|<\/mark>/g;
    const t = md.slice(a, b).replace(weg, "");
    if (wert === "")
        return { von: a, bis: b, neu: t, a: a, b: a + t.length };
    const vorn = /^\s*/.exec(t)[0].length, hinten = /\s*$/.exec(t.slice(vorn))[0].length;
    const kern = t.slice(vorn, t.length - hinten), o = auf(wert);
    return { von: a, bis: b, neu: t.slice(0, vorn) + o + kern + zuT + t.slice(t.length - hinten), a: a + vorn + o.length, b: a + vorn + o.length + kern.length };
}

// --- Blöcke (für den Griff links neben dem Text) ---
// Zeilen des Blocks, zu dem Zeile z gehört → [a, b] oder null (Leerzeile, Kopfdaten).
// Codeblock, Tabelle und Zitat ganz, ein Listenpunkt samt Unterpunkten, ein Aufklapp-Block samt Inhalt.
function blockUmfang(info, z) {
    const x = info[z];
    if (!x || x.art === "leer" || x.art === "kopf")
        return null;
    let a = z, b = z;
    const art = x.art;
    if (art === "code" || art === "zaun") {
        while (a > 0 && !(info[a].art === "zaun" && !info[a].ende))
            a--;
        b = a;
        while (b + 1 < info.length && (info[b + 1].art === "code" || info[b + 1].art === "zaun" && info[b + 1].ende)) {
            b++;
            if (info[b].art === "zaun")
                break;
        }
    } else if (art === "tabelle" || art === "trenn") {
        while (a > 0 && /^(tabelle|trenn)$/.test(info[a - 1].art))
            a--;
        while (b + 1 < info.length && /^(tabelle|trenn)$/.test(info[b + 1].art))
            b++;
    } else if (art === "callout") {
        while (a > 0 && !info[a].erste && info[a - 1].art === "callout")
            a--;
        while (b + 1 < info.length && info[b + 1].art === "callout" && !info[b + 1].erste)
            b++;
    } else if (art === "zitat") {
        while (a > 0 && info[a - 1].art === "zitat")
            a--;
        while (b + 1 < info.length && info[b + 1].art === "zitat")
            b++;
    } else if (art === "klapp" || art === "klappkopf" || art === "klappende") {
        const tiefe = x.klapp || 0;
        if (art === "klappkopf")
            a = z - 1;
        if (art === "klappende") {
            while (a > 0 && !(info[a].art === "klapp" && (info[a].klapp || 0) === tiefe))
                a--;
        } else
            while (b + 1 < info.length && !(info[b].art === "klappende" && (info[b].klapp || 0) === tiefe && b > a))
                b++;
    } else if (art === "punkt" || art === "nummer" || art === "aufgabe") {
        while (b + 1 < info.length && /^(punkt|nummer|aufgabe)$/.test(info[b + 1].art) && info[b + 1].ebene > x.ebene)
            b++;
    }
    return [a, b];
}
function _zeilenVon(md) {
    return { z: String(md).split("\n"), anf: anfaenge(md) };
}
// Zeilen a..b vor Zeile ziel setzen (0 … Zeilenzahl). → Änderung oder null
function verschiebeBlock(md, a, b, ziel) {
    const { z, anf } = _zeilenVon(md);
    if (ziel >= a && ziel <= b + 1)
        return null;
    const block = z.slice(a, b + 1);
    let vonZ, bisZ, neu, start;
    if (ziel < a) {
        neu = block.concat(z.slice(ziel, a));
        vonZ = ziel;
        bisZ = b;
        start = anf[ziel];
    } else {
        const mitte = z.slice(b + 1, ziel);
        neu = mitte.concat(block);
        vonZ = a;
        bisZ = ziel - 1;
        start = anf[a] + mitte.join("\n").length + 1;
    }
    const von = anf[vonZ], bis = anf[bisZ] + z[bisZ].length;
    return { von: von, bis: bis, neu: neu.join("\n"), a: start + block[0].length, b: start + block[0].length };
}
function dupliziereBlock(md, a, b) {
    const { z, anf } = _zeilenVon(md);
    const ende = anf[b] + z[b].length, t = z.slice(a, b + 1).join("\n");
    return { von: ende, bis: ende, neu: "\n" + t, a: ende + 1 + z[a].length, b: ende + 1 + z[a].length };
}
function loescheBlock(md, a, b) {
    const { z, anf } = _zeilenVon(md);
    if (b + 1 < z.length)
        return { von: anf[a], bis: anf[b + 1], neu: "", a: anf[a], b: anf[a] };
    if (a > 0)
        return { von: anf[a] - 1, bis: md.length, neu: "", a: anf[a] - 1, b: anf[a] - 1 };
    return { von: 0, bis: md.length, neu: "", a: 0, b: 0 };
}

// --- Aufklapp-Blöcke ---
function aufklappText() {
    return "<details open>\n<summary></summary>\n\n</details>";
}
// Stelle für den Cursor im Titel eines neuen Aufklapp-Blocks
function aufklappCursor() {
    return "<details open>\n<summary>".length;
}
// Auf- oder zuklappen (Zeile z: <details> oder <summary>). → Änderung oder null
function klappUm(md, info, anf, z) {
    const k = info[z] && info[z].art === "klappkopf" ? z - 1 : z;
    if (!info[k] || info[k].art !== "klapp")
        return null;
    const ende = k + 1 < anf.length ? anf[k + 1] - 1 : md.length;
    const s = md.slice(anf[k], ende), einzug = /^\s*/.exec(s)[0];
    return { von: anf[k], bis: ende, neu: einzug + (info[k].offen ? "<details>" : "<details open>") };
}
// Aufklapp-Block auflösen: der Titel wird ein Absatz, der Inhalt bleibt.
function klappWeg(md, info, anf, z) {
    const u = blockUmfang(info, z);
    if (!u || info[u[0]].art !== "klapp")
        return null;
    const { z: zl } = _zeilenVon(md);
    const kopf = info[u[0] + 1] && info[u[0] + 1].art === "klappkopf" ? u[0] + 1 : -1;
    const titel = kopf >= 0 ? zl[kopf].slice(info[kopf].marke, info[kopf].ende) : "";
    const innen = zl.slice(kopf >= 0 ? kopf + 1 : u[0] + 1, info[u[1]].art === "klappende" ? u[1] : u[1] + 1);
    const neu = [titel].concat(innen).join("\n");
    const von = anf[u[0]], bis = anf[u[1]] + zl[u[1]].length;
    return { von: von, bis: bis, neu: neu, a: von, b: von };
}

// --- Markdown-Kürzel beim Tippen ---
// „[] “ oder „[ ] “ am Zeilenanfang wird eine Aufgabe. d = Änderung, die gerade getippt wurde.
function kurz(md, anf, d) {
    if (d.alt !== "" || d.neu !== " ")
        return null;
    const z = zeileVon(anf, d.pos), vor = md.slice(anf[z], d.pos + 1);
    const m = /^(\s*)\[ ?\] $/.exec(vor);
    if (m)
        return { von: anf[z], bis: d.pos + 1, neu: m[1] + "- [ ] ", a: anf[z] + m[1].length + 6, b: anf[z] + m[1].length + 6 };
    return null;
}
// Enter auf einem öffnenden Codezaun ohne Gegenstück: Block gleich schließen, Cursor hinein.
function zaunZu(md, info, anf, z) {
    const x = info[z];
    if (!x || x.art !== "zaun" || x.ende)
        return null;
    for (let i = z + 1; i < info.length; i++)
        if (info[i].art === "zaun" && info[i].ende)
            return null;
    const ende = z + 1 < anf.length ? anf[z + 1] - 1 : md.length;
    const s = md.slice(anf[z], ende), m = /^(\s{0,3})(`{3,}|~{3,})/.exec(s);
    return { von: ende, bis: ende, neu: "\n\n" + m[1] + m[2], a: ende + 1, b: ende + 1 };
}

// --- Inhaltsverzeichnis und Anker ---
function anker(t) {
    return String(t).toLowerCase().trim().replace(/[^0-9a-z\u00C0-\u024F\u0370-\u03FF\u0400-\u04FF\s_-]/g, "").replace(/\s/g, "-");
}
function inhaltsverzeichnis(md, info) {
    const g = gliederung(md, info);
    if (g.length === 0)
        return "";
    const min = g.reduce((m, p) => Math.min(m, p.ebene), 6);
    return g.map(p => "  ".repeat(p.ebene - min) + "- [" + p.text + "](#" + anker(p.text) + ")").join("\n");
}
// Stelle der Überschrift zum Anker (oder -1)
function ankerStelle(md, info, name) {
    let n = String(name);
    try {
        n = decodeURIComponent(n);
    } catch (e) {}
    const ziel = anker(n);
    const p = gliederung(md, info).find(x => anker(x.text) === ziel);
    return p ? p.pos : -1;
}

// Zeichen ohne Zeilenumbrüche und ohne versteckte Markdown-Zeichen (ungefähr, wie man sie sieht)
function zeichen(t) {
    return String(t).split("\n").map(s => s.replace(VORLAUF, "").replace(/<\/?(u|ins|span|mark|details|summary)\b[^>]*>/g, "").replace(/\*\*|__|~~|==|`/g, "")).join("").length;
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

// Spalten: Markdown kennt kein Nebeneinander – eine Tabelle mit n Spalten (Kopf = Spaltenname),
// die andere Programme genauso lesen. → Text; der Cursor gehört in die erste Zelle
function spaltenTabelle(n, de) {
    const k = [], t = [], z = [];
    for (let i = 1; i <= n; i++) {
        k.push((de ? "Spalte " : "Column ") + i);
        t.push("--------");
        z.push("        ");
    }
    return "| " + k.join(" | ") + " |\n| " + t.join(" | ") + " |\n| " + z.join(" | ") + " |";
}
// Vorschläge für „@“: Tage → [{ id: "datum:…", text, info }]
function datumsVorschlaege(heute, de) {
    const tag = n => new Date(heute.getFullYear(), heute.getMonth(), heute.getDate() + n);
    const montag = tag(((8 - heute.getDay()) % 7) || 7);
    const l = [[de ? "Heute" : "Today", tag(0)], [de ? "Morgen" : "Tomorrow", tag(1)], [de ? "Gestern" : "Yesterday", tag(-1)], [de ? "Nächster Montag" : "Next Monday", montag], [de ? "In einer Woche" : "In a week", tag(7)]];
    return l.map(x => ({ id: "datum:" + datumText(x[1], de), text: x[0], info: datumText(x[1], de) }));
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
const BSP_EN = {
    absatz: "Just start writing.", titel1: "# Heading", titel2: "## Heading", titel3: "### Heading", zitat: "> A wise sentence.",
    "callout:info": "> [!info] Note\n> The important bits at a glance.", "callout:tip": "> [!tip] Tip\n> Here is a shortcut.", "callout:warning": "> [!warning] Careful\n> Don't forget!",
    linie: "Above\n───────────\nBelow", aufklapp: "▸ More\n    Hidden content", punkt: "• Milk\n• Bread", nummer: "1. First\n2. Second", aufgabe: "☐ Shopping\n☑ Workout",
    tabelle: "Name  │ Value\n──────┼──────\nA     │ 1", spalten2: "Left    │ Right\n…       │ …", spalten3: "One │ Two │ Three\n…   │ …   │ …",
    bild: "🖼  Image from your files", datei: "📎 Invoice.pdf", code: "```\necho hello\n```", verweis: "See [[Project plan]]", erwaehnung: "Due @2026-12-28", datum: "@2026-12-28",
    inhalt: "- [Introduction](#introduction)\n- [Plan](#plan)"
};
// gruppe: Abschnitt im Menü; info: kurze Beschreibung; bsp: kleine Vorschau (Markdown, schlicht gezeigt)
function befehle(de) {
    const g = (gde, gen, l) => l.map(b => Object.assign({ gde: gde, gen: gen }, b, de === false && BSP_EN[b.id] ? { bsp: BSP_EN[b.id] } : {}));
    return [].concat(
        g("Grundblöcke", "Basic blocks", [
            { id: "absatz", symbol: "notes", de: "Text", en: "Text", ide: "Einfacher Absatz", ien: "Plain paragraph", such: "text absatz paragraph normal", bsp: "Einfach losschreiben." },
            { id: "titel1", symbol: "format_h1", de: "Überschrift 1", en: "Heading 1", ide: "Große Abschnittsüberschrift", ien: "Big section heading", such: "h1 titel ueberschrift heading", bsp: "# Überschrift" },
            { id: "titel2", symbol: "format_h2", de: "Überschrift 2", en: "Heading 2", ide: "Mittlere Überschrift", ien: "Medium heading", such: "h2 titel ueberschrift heading", bsp: "## Überschrift" },
            { id: "titel3", symbol: "format_h3", de: "Überschrift 3", en: "Heading 3", ide: "Kleine Überschrift", ien: "Small heading", such: "h3 titel ueberschrift heading", bsp: "### Überschrift" },
            { id: "zitat", symbol: "format_quote", de: "Zitat", en: "Quote", ide: "Text mit Balken links", ien: "Text with a bar on the left", such: "zitat quote", bsp: "> Ein kluger Satz." },
            { id: "callout:info", symbol: "info", de: "Hinweis-Kasten", en: "Callout", ide: "Hervorgehobener Kasten mit Symbol", ien: "Highlighted box with an icon", such: "callout hinweis kasten info box notiz", bsp: "> [!info] Hinweis\n> Wichtiges auf einen Blick." },
            { id: "callout:tip", symbol: "lightbulb", de: "Tipp-Kasten", en: "Tip callout", ide: "Grüner Kasten für Tipps", ien: "Green box for tips", such: "callout tipp tip kasten idee", bsp: "> [!tip] Tipp\n> So geht es schneller." },
            { id: "callout:warning", symbol: "warning", de: "Achtung-Kasten", en: "Warning callout", ide: "Roter Kasten für Warnungen", ien: "Red box for warnings", such: "callout achtung warnung warning kasten", bsp: "> [!warning] Achtung\n> Nicht vergessen!" },
            { id: "linie", symbol: "horizontal_rule", de: "Trennlinie", en: "Divider", ide: "Linie zwischen Abschnitten", ien: "Line between sections", such: "linie trenner divider hr", bsp: "Oben\n───────────\nUnten" },
            { id: "aufklapp", symbol: "arrow_drop_down_circle", de: "Aufklapp-Block", en: "Toggle block", ide: "Inhalt zum Ein- und Ausklappen", ien: "Content you can fold", such: "aufklappen einklappen toggle details falten", bsp: "▸ Mehr dazu\n    Versteckter Inhalt" }
        ]),
        g("Listen", "Lists", [
            { id: "punkt", symbol: "format_list_bulleted", de: "Liste", en: "Bulleted list", ide: "Einfache Aufzählung", ien: "Simple bullets", such: "liste aufzaehlung bullet list ul", bsp: "• Milch\n• Brot" },
            { id: "nummer", symbol: "format_list_numbered", de: "Nummerierte Liste", en: "Numbered list", ide: "Schritte der Reihe nach", ien: "Steps in order", such: "nummer zahlen numbered ol", bsp: "1. Erstens\n2. Zweitens" },
            { id: "aufgabe", symbol: "checklist", de: "Checkliste", en: "Checklist", ide: "Aufgaben zum Abhaken", ien: "Tasks to tick off", such: "aufgabe todo checkliste task", bsp: "☐ Einkaufen\n☑ Sport" }
        ]),
        g("Tabellen und Spalten", "Tables and columns", [
            { id: "tabelle", symbol: "table", de: "Tabelle", en: "Table", ide: "Zeilen und Spalten, Tab springt weiter", ien: "Rows and columns, Tab moves on", such: "tabelle table", bsp: "Name  │ Wert\n──────┼─────\nA     │ 1" },
            { id: "spalten2", symbol: "view_column_2", de: "Zwei Spalten", en: "Two columns", ide: "Zwei Bereiche nebeneinander", ien: "Two areas side by side", such: "spalten zwei columns nebeneinander layout", bsp: "Links   │ Rechts\n…       │ …" },
            { id: "spalten3", symbol: "view_week", de: "Drei Spalten", en: "Three columns", ide: "Drei Bereiche nebeneinander", ien: "Three areas side by side", such: "spalten drei columns nebeneinander layout", bsp: "Eins │ Zwei │ Drei\n…    │ …    │ …" }
        ]),
        g("Medien", "Media", [
            { id: "bild", symbol: "image", de: "Bild …", en: "Image …", ide: "Foto oder Grafik einfügen", ien: "Insert a photo or graphic", such: "bild foto image picture", bsp: "🖼  Bild aus deinen Dateien" },
            { id: "datei", symbol: "attach_file", de: "Datei anhängen …", en: "Attach file …", ide: "PDF oder andere Datei als Karte", ien: "PDF or other file as a card", such: "datei anhang anhaengen file attachment pdf", bsp: "📎 Rechnung.pdf" },
            { id: "code", symbol: "code_blocks", de: "Code", en: "Code", ide: "Quelltext in fester Schrift", ien: "Source code in monospace", such: "code quelltext snippet", bsp: "```\necho hallo\n```" }
        ]),
        g("Verweise und Datum", "Links and dates", [
            { id: "verweis", symbol: "link", de: "Verweis auf Seite", en: "Link to page", ide: "Die Zielseite zeigt ihn unten als Rückverweis", ien: "The target lists it as a backlink", such: "verweis link notiz seite wiki", bsp: "Siehe [[Projektplan]]" },
            { id: "erwaehnung", symbol: "alternate_email", de: "Erwähnung (@)", en: "Mention (@)", ide: "Datum oder Seite erwähnen", ien: "Mention a date or page", such: "erwaehnung mention at datum seite", bsp: "Fällig @28.12.2026" },
            { id: "datum", symbol: "today", de: "Datum von heute", en: "Today's date", ide: "Als Datum-Chip", ien: "As a date chip", such: "datum heute date today", bsp: "@28.12.2026" },
            { id: "inhalt", symbol: "toc", de: "Inhaltsverzeichnis", en: "Table of contents", ide: "Alle Überschriften als Verweise", ien: "All headings as links", such: "inhalt verzeichnis toc gliederung contents", bsp: "- [Einleitung](#einleitung)\n- [Plan](#plan)" }
        ]),
        g("Vorlagen", "Templates", vorlagen().map(v => ({ id: "vorlage:" + v.id, symbol: v.symbol, de: "Vorlage: " + v.de, en: "Template: " + v.en, ide: v.ide, ien: v.ien, such: "vorlage template " + v.id + " " + v.en.toLowerCase(), bsp: vorlage(v.id, de !== false, new Date()) })))
    );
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
// Kleine Vorschau (Menü, Vorlagen-Galerie): Markdown → schlichtes StyledText-HTML
function vorschauHtml(md) {
    return String(md).split("\n").slice(0, 40).map(z => {
        const w = z.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
        let m;
        if ((m = /^(#{1,3}) (.*)$/.exec(w)))
            return "<b><font size=\"" + (m[1].length === 1 ? 5 : 4) + "\">" + m[2] + "</font></b>";
        if ((m = /^- \[ \] ?(.*)$/.exec(w)))
            return "○ " + m[1];
        if ((m = /^- (.*)$/.exec(w)))
            return "• " + m[1];
        if ((m = /^&gt; \[!(\w+)\] ?(.*)$/.exec(w)))
            return "<b>" + (/^(warning|caution|danger)/.test(m[1]) ? "⚠️ " : /^tip/.test(m[1]) ? "💡 " : "ℹ️ ") + m[2] + "</b>";
        if ((m = /^&gt; ?(.*)$/.exec(w)))
            return "<i>" + m[1] + "</i>";
        if (/^\| ?-/.test(w))
            return "";
        if (/^\|/.test(w))
            return "<tt>" + w.replace(/^\|\s*|\s*\|$/g, "").split("|").map(c => c.trim() || "…").join("  │  ") + "</tt>";
        return w.replace(/\*\*([^*]+)\*\*/g, "<b>$1</b>").replace(/(^|\s)@(\S+)/g, "$1<u>$2</u>").replace(/\[\[([^\]|]+)\]\]/g, "<u>$1</u>");
    }).join("<br>");
}
// Vorlagen für die Galerie und das „/“-Menü
function vorlagen() {
    return [
        { id: "besprechung", symbol: "groups", de: "Besprechung", en: "Meeting", ide: "Teilnehmer, Themen, Beschlüsse, Aufgaben", ien: "Attendees, topics, decisions, action items" },
        { id: "projekt", symbol: "rocket_launch", de: "Projekt", en: "Project", ide: "Ziel, Meilensteine, nächste Schritte", ien: "Goal, milestones, next steps" },
        { id: "tagebuch", symbol: "auto_stories", de: "Tagebuch", en: "Journal", ide: "Was gut war, was du gelernt hast, morgen", ien: "Good things, lessons, tomorrow" },
        { id: "leseliste", symbol: "menu_book", de: "Leseliste", en: "Reading list", ide: "Bücher und Artikel mit Stand", ien: "Books and articles with status" },
        { id: "wochenplan", symbol: "date_range", de: "Wochenplan", en: "Weekly plan", ide: "Ziele und jeder Tag der Woche", ien: "Goals and each day of the week" },
        { id: "aufgaben", symbol: "task_alt", de: "Aufgaben", en: "Tasks", ide: "Heute, diese Woche, irgendwann", ien: "Today, this week, someday" }
    ];
}
function vorlage(name, de, d) {
    const tage = de ? ["Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag"] : ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];
    const heute = datumText(d, de);
    if (name === "besprechung")
        return de ? "# Besprechung " + heute + "\n\n**Dabei:** \n\n## Themen\n- \n\n## Beschlüsse\n- \n\n## Aufgaben\n- [ ] " : "# Meeting " + heute + "\n\n**Attendees:** \n\n## Topics\n- \n\n## Decisions\n- \n\n## Action items\n- [ ] ";
    if (name === "tagebuch")
        return de ? "# " + tage[d.getDay()] + ", " + heute + "\n\n## Heute war gut\n- \n\n## Gelernt\n- \n\n## Morgen\n- [ ] " : "# " + tage[d.getDay()] + ", " + heute + "\n\n## Good things today\n- \n\n## Learned\n- \n\n## Tomorrow\n- [ ] ";
    if (name === "projekt")
        return de ? "# Projekt \n\n**Ziel:** \n**Bis:** \n**Stand:** Geplant\n\n## Worum es geht\n\n\n## Meilensteine\n- [ ] \n\n## Nächste Schritte\n- [ ] \n\n## Notizen\n" : "# Project \n\n**Goal:** \n**Due:** \n**Status:** Planned\n\n## What it is about\n\n\n## Milestones\n- [ ] \n\n## Next steps\n- [ ] \n\n## Notes\n";
    if (name === "leseliste")
        return de ? "# Leseliste\n\n> [!tip] So geht's\n> Stand: offen, lese ich, gelesen. Sterne von 1 bis 5.\n\n| Titel | Autor | Stand | Sterne |\n| --- | --- | --- | --- |\n|  |  | offen |  |\n\n## Gedanken\n- " : "# Reading list\n\n> [!tip] How it works\n> Status: to read, reading, done. Stars from 1 to 5.\n\n| Title | Author | Status | Stars |\n| --- | --- | --- | --- |\n|  |  | to read |  |\n\n## Thoughts\n- ";
    if (name === "wochenplan") {
        const mo = new Date(d.getFullYear(), d.getMonth(), d.getDate() - (d.getDay() + 6) % 7);
        const tag = k => { const x = new Date(mo.getFullYear(), mo.getMonth(), mo.getDate() + k); return tage[x.getDay()] + " @" + datumText(x, de); };
        let t = (de ? "# Woche ab " : "# Week of ") + datumText(mo, de) + "\n\n## " + (de ? "Ziele" : "Goals") + "\n- [ ] \n";
        for (let k = 0; k < 7; k++)
            t += "\n## " + tag(k) + "\n- [ ] \n";
        return t;
    }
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
        const x = info[i], a = x.art, links = 26 * (x.klapp || 0);
        if (x.zu)
            continue;
        if (a === "punkt" || a === "nummer" || a === "aufgabe")
            l.push({ art: a, zeile: i, bisZeile: i, marke: x.marke, ebene: x.ebene, an: !!x.an, stelle: x.stelle || 0, text: x.nummer || "", ziel: "", links: links });
        else if (a === "linie" || a === "bild")
            l.push({ art: a, zeile: i, bisZeile: i, marke: 0, ebene: 0, an: false, stelle: 0, text: "", ziel: x.ziel || "", links: links });
        else if (a === "klappkopf")
            l.push({ art: "klapp", zeile: i, bisZeile: i, marke: x.marke, ebene: 0, an: !!x.offen, stelle: 0, text: x.leer ? "leer" : "", ziel: "", links: links });
        else if (a === "datei")
            l.push({ art: "datei", zeile: i, bisZeile: i, marke: x.marke, ebene: 0, an: false, stelle: x.ende, text: "", ziel: x.ziel, links: links });
        else if (a === "callout") {
            const vorher = l[l.length - 1];
            if (!x.erste && vorher && vorher.art === "callout" && vorher.bisZeile === i - 1)
                vorher.bisZeile = i;
            else
                l.push({ art: "callout", zeile: i, bisZeile: i, marke: 0, ebene: 0, an: false, stelle: 0, text: x.typ || "info", ziel: "", links: links });
        } else if (a === "zitat" || a === "code" || a === "zaun" || a === "tabelle" || a === "trenn") {
            const gruppe = a === "zaun" || a === "code" ? "code" : a === "trenn" ? "tabelle" : a;
            const vorher = l[l.length - 1];
            if (vorher && vorher.art === gruppe && vorher.bisZeile === i - 1 && !(gruppe === "code" && vorher.zu))
                vorher.bisZeile = i;
            else
                l.push({ art: gruppe, zeile: i, bisZeile: i, marke: 0, ebene: 0, an: false, stelle: 0, text: a === "zaun" ? (x.sprache || "") : "", ziel: "", rohr: x.rohr || [], links: links });
            if (a === "zaun" && x.ende)
                l[l.length - 1].zu = true;
        }
    }
    return l;
}
