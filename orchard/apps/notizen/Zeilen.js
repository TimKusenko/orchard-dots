.pragma library
.import "../assistent/markdown.js" as Markdown
// Reine Textarbeit der Notizen: Datei ↔ Schreibfläche, Listen fortsetzen, Blöcke zum Lesen.

// Datei → Schreibfläche: ohne BOM, Zeilenenden als \n.
function zumZeigen(roh) {
    return String(roh).replace(/^\ufeff/, "").replace(/\r\n?/g, "\n");
}

// Schreibfläche → Datei. Die Schreibfläche macht aus geschützten Leerzeichen gewöhnliche und
// kennt nur \n. Damit nichts heimlich umgeschrieben wird, behalten unveränderte Zeilen ihre
// Bytes, BOM und Zeilenenden bleiben, wie die Datei sie hatte.
function zurDatei(alt, neu) {
    alt = String(alt);
    const bom = alt.startsWith("\ufeff");
    const rumpf = bom ? alt.slice(1) : alt;
    const crlf = (rumpf.match(/\r\n/g) || []).length > (rumpf.match(/(^|[^\r])\n/g) || []).length / 2 && rumpf.includes("\r\n");
    const vorrat = new Map();
    for (const z of rumpf.split(/\r\n|\n|\r/)) {
        const n = glatt(z);
        if (n !== z) {
            if (!vorrat.has(n))
                vorrat.set(n, []);
            vorrat.get(n).push(z);
        }
    }
    const zeilen = String(neu).split("\n").map(z => vorrat.has(z) && vorrat.get(z).length > 0 ? vorrat.get(z).shift() : z);
    return (bom ? "\ufeff" : "") + zeilen.join(crlf ? "\r\n" : "\n");
}
function glatt(z) {
    return z.replace(/[\u00a0\u202f]/g, " ").replace(/[\u2028\u2029]/g, "\n");
}

// Enter in einer Liste: nächster Punkt mit demselben Zeichen; ein leerer Punkt beendet die Liste.
// → { weg: Zeichen vor dem Cursor, die wegfallen, neu: einzufügender Text } oder null
function weiterListe(zeile) {
    const m = /^(\s*)([-*+]\s+\[[ xX]\]\s+|[-*+]\s+|(\d{1,9})([.)])\s+|>\s?)(.*)$/.exec(zeile);
    if (!m)
        return null;
    if (m[5].trim() === "")
        return { weg: zeile.length, neu: "" };
    let marke = m[2];
    if (/\[[xX]\]/.test(marke))
        marke = marke.replace(/\[[xX]\]/, "[ ]");
    if (m[3])
        marke = (Number(m[3]) + 1) + m[4] + " ";
    return { weg: 0, neu: "\n" + m[1] + marke };
}

// Aufgabe in Zeile i umschalten; gibt den neuen Text zurück.
function haken(text, i) {
    const z = text.split("\n");
    if (i < 0 || i >= z.length)
        return text;
    z[i] = z[i].replace(/^(\s*[-*+]\s+\[)([ xX])(\])/, (_, a, b, c) => a + (b === " " ? "x" : " ") + c);
    return z.join("\n");
}

function zeile(t, stil) {
    // [[Verweis|Text]] zu anderen Notizen wie in Obsidian
    return Markdown.zeile(t, stil).replace(/\[\[([^\]|]+?)(?:\|([^\]]+))?\]\]/g, (_, ziel, text) => '<a href="notiz:' + encodeURIComponent(ziel.replace(/&amp;/g, "&").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, '"').replace(/&#39;/g, "'")) + '" style="color:' + stil.akzent + ';text-decoration:none">' + (text || ziel) + "</a>");
}

// Zum Lesen: [{ art, zeile (erste Zeile in der Datei), … }]
// art: titel (ebene, html), absatz (html), aufgabe (an, ebene, html), punkt (marke, ebene, html),
// zitat (html), code (text), linie, leer
function bloecke(text, stil) {
    const z = String(text).split("\n");
    const aus = [];
    let absatz = null;
    const schluss = () => {
        if (absatz)
            aus.push({ art: "absatz", zeile: absatz.zeile, html: absatz.teile.map(t => zeile(t, stil)).join("<br>") });
        absatz = null;
    };
    let i = 0;
    // Kopfdaten (YAML) wie in Obsidian: leise als Code zeigen
    if (z[0] === "---") {
        const ende = z.indexOf("---", 1);
        if (ende > 0) {
            aus.push({ art: "code", zeile: 0, text: z.slice(1, ende).join("\n") });
            i = ende + 1;
        }
    }
    for (; i < z.length; i++) {
        const s = z[i];
        let m;
        if ((m = /^\s{0,12}(`{3,}|~{3,})/.exec(s))) {
            schluss();
            const start = i, code = [];
            const ende = new RegExp("^\\s*" + (m[1][0] === "`" ? "`" : "~") + "{" + m[1].length + ",}\\s*$");
            while (++i < z.length && !ende.test(z[i]))
                code.push(z[i]);
            aus.push({ art: "code", zeile: start, text: code.join("\n") });
        } else if (s.trim() === "") {
            schluss();
            if (aus.length > 0 && aus[aus.length - 1].art !== "leer")
                aus.push({ art: "leer", zeile: i });
        } else if ((m = /^\s{0,3}(#{1,6})\s+(.*?)\s*#*$/.exec(s))) {
            schluss();
            aus.push({ art: "titel", zeile: i, ebene: m[1].length, html: zeile(m[2], stil) });
        } else if (/^\s{0,3}([-*_])(\s*\1){2,}\s*$/.test(s)) {
            schluss();
            aus.push({ art: "linie", zeile: i });
        } else if ((m = /^(\s*)[-*+]\s+\[([ xX])\]\s?(.*)$/.exec(s))) {
            schluss();
            aus.push({ art: "aufgabe", zeile: i, an: m[2] !== " ", ebene: Math.min(6, Math.floor(m[1].replace(/\t/g, "    ").length / 2)), html: zeile(m[3], stil) });
        } else if ((m = /^(\s*)([-*+]|\d{1,9}[.)])\s+(.*)$/.exec(s))) {
            schluss();
            aus.push({ art: "punkt", zeile: i, marke: /\d/.test(m[2]) ? m[2] : "•", ebene: Math.min(6, Math.floor(m[1].replace(/\t/g, "    ").length / 2)), html: zeile(m[3], stil) });
        } else if (/^\s{0,3}>/.test(s)) {
            schluss();
            const start = i, q = [];
            for (; i < z.length && /^\s{0,3}>/.test(z[i]); i++)
                q.push(zeile(z[i].replace(/^\s{0,3}>\s?/, ""), stil));
            i--;
            aus.push({ art: "zitat", zeile: start, html: q.join("<br>") });
        } else {
            if (!absatz)
                absatz = { zeile: i, teile: [] };
            absatz.teile.push(s.trim());
        }
    }
    schluss();
    return aus;
}

function sauber(t) {
    return Markdown.sauber(t);
}

// Name der Konflikt-Kopie neben pfad: „Plan (Konflikt 2026-12-21 10-15-30).md“, bei Bedarf mit Zähler.
function konfliktName(pfad, wann, wort, n) {
    const i = pfad.lastIndexOf("."), stamm = i > pfad.lastIndexOf("/") ? pfad.slice(0, i) : pfad, endung = i > pfad.lastIndexOf("/") ? pfad.slice(i) : ".md";
    const z = d => String(d).padStart(2, "0");
    const zeit = wann.getFullYear() + "-" + z(wann.getMonth() + 1) + "-" + z(wann.getDate()) + " " + z(wann.getHours()) + "-" + z(wann.getMinutes()) + "-" + z(wann.getSeconds());
    return stamm + " (" + wort + " " + zeit + (n > 1 ? " " + n : "") + ")" + endung;
}
