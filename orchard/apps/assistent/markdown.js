.pragma library
// Markdown → Blöcke. Sicher, weil alles zuerst entschärft wird und nur die Tags unten entstehen können:
// b, i, s, br, a, span, table, tr, th, td. Bilder werden nie geladen, Verweise stehen kodiert in href und öffnen erst nach Rückfrage.

function sauber(s) {
    return String(s).replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;").replace(/'/g, "&#39;");
}

function verweis(text, ziel, stil) {
    if (!/^https?:\/\/[^\s"<>\\]+$/i.test(ziel) || ziel.length > 2000)
        return text + (ziel ? " (" + sauber(ziel.slice(0, 300)) + ")" : "");
    let kodiert;
    try {
        kodiert = encodeURIComponent(ziel).replace(/'/g, "%27");
    } catch (e) {
        return text;
    }
    return '<a href="' + kodiert + '" style="color:' + stil.akzent + '">' + text + "</a>";
}

const MUSTER = /(`+)([^`]|[^`][^]*?[^`])\1(?!`)|!\[([^\]]*)\]\(\s*([^)\s]*)[^)]*\)|\[([^\[\]]+)\]\(\s*([^()\s]*(?:\([^()\s]*\)[^()\s]*)*)(?:\s+[^)]*)?\)|<?(https?:\/\/[^\s<>"'`\])]+[^\s<>"'`\]).,;:!?])>?|\*\*(\S|\S[^]*?\S)\*\*|__(\S|\S[^]*?\S)__(?!\w)|~~(\S|\S[^]*?\S)~~|\*(\S|\S[^*]*?\S)\*|\b_(\S|\S[^_]*?\S)_\b|\\([\\`*_{}\[\]()#+\-.!~|<>])/;

function zeile(s, stil, tiefe) {
    tiefe = tiefe || 0;
    if (tiefe > 6 || s.length > 20000)
        return sauber(s);
    let aus = "", m;
    while ((m = MUSTER.exec(s)) !== null) {
        aus += sauber(s.slice(0, m.index));
        const innen = t => zeile(t, stil, tiefe + 1);
        if (m[1])
            aus += '<span style="font-family:\'' + stil.mono + "';background-color:" + stil.grund + '">' + sauber(m[2].trim()) + "</span>";
        else if (m[3] !== undefined)
            aus += verweis("▣ " + sauber(m[3] || "…"), m[4], stil);
        else if (m[5])
            aus += verweis(sauber(m[5]), m[6], stil);
        else if (m[7])
            aus += verweis(sauber(m[7]), m[7], stil);
        else if (m[8] || m[9])
            aus += "<b>" + innen(m[8] || m[9]) + "</b>";
        else if (m[10])
            aus += "<s>" + innen(m[10]) + "</s>";
        else if (m[11] || m[12])
            aus += "<i>" + innen(m[11] || m[12]) + "</i>";
        else
            aus += sauber(m[13]);
        s = s.slice(m.index + m[0].length);
    }
    return aus + sauber(s);
}

const LISTE = /^(\s*)([-*+]|\d{1,9}[.)])\s+(.*)$/;
const ZAUN = /^\s{0,12}(`{3,}|~{3,})\s*([^\s`]*)/;

function zellen(z) {
    return z.trim().replace(/^\||\|$/g, "").split("|").map(x => x.trim());
}

// Ergebnis: [{art: "text"|"titel"|"liste"|"zitat"|"tabelle"|"code"|"linie", …}]
function bloecke(text, stil) {
    const z = String(text).replace(/\r\n?/g, "\n").split("\n");
    const aus = [];
    let absatz = [];
    const schluss = () => {
        if (absatz.length)
            aus.push({ art: "text", html: zeile(absatz.join("\n"), stil).replace(/\n/g, "<br>") });
        absatz = [];
    };
    for (let i = 0; i < z.length; i++) {
        let m;
        if ((m = ZAUN.exec(z[i]))) {
            schluss();
            const ende = new RegExp("^\\s*" + m[1][0] + "{" + m[1].length + ",}\\s*$");
            const code = [];
            while (++i < z.length && !ende.test(z[i]))
                code.push(z[i]);
            aus.push({ art: "code", sprache: m[2].slice(0, 30), text: code.join("\n") });
        } else if (z[i].trim() === "") {
            schluss();
        } else if ((m = /^\s{0,3}(#{1,6})\s+(.*?)\s*#*$/.exec(z[i]))) {
            schluss();
            aus.push({ art: "titel", ebene: m[1].length, html: zeile(m[2], stil) });
        } else if (/^\s{0,3}([-*_])(\s*\1){2,}\s*$/.test(z[i])) {
            schluss();
            aus.push({ art: "linie" });
        } else if (/^\s{0,3}>/.test(z[i])) {
            schluss();
            const q = [];
            for (; i < z.length && /^\s{0,3}>/.test(z[i]); i++)
                q.push(z[i].replace(/^\s{0,3}>\s?/, ""));
            i--;
            aus.push({ art: "zitat", html: zeile(q.join("\n"), stil).replace(/\n/g, "<br>") });
        } else if (LISTE.test(z[i])) {
            schluss();
            const p = [];
            for (; i < z.length; i++) {
                if ((m = LISTE.exec(z[i]))) {
                    const haken = /^\[([ xX])\]\s+(.*)$/.exec(m[3]);
                    p.push({ ebene: Math.min(5, Math.floor(m[1].replace(/\t/g, "    ").length / 2)), marke: haken ? (haken[1] === " " ? "☐" : "☑") : /\d/.test(m[2]) ? m[2] : "•", roh: haken ? haken[2] : m[3] });
                } else if (/^\s+\S/.test(z[i]) && !ZAUN.test(z[i])) {
                    p[p.length - 1].roh += "\n" + z[i].trim();
                } else if (z[i].trim() === "" && i + 1 < z.length && LISTE.test(z[i + 1])) {
                    continue;
                } else {
                    break;
                }
            }
            i--;
            aus.push({ art: "liste", punkte: p.map(x => ({ ebene: x.ebene, marke: x.marke, html: zeile(x.roh, stil).replace(/\n/g, "<br>") })) });
        } else if (z[i].includes("|") && i + 1 < z.length && /^\s*\|?\s*:?-+:?\s*(\|\s*:?-+:?\s*)*\|?\s*$/.test(z[i + 1]) && z[i + 1].includes("-") && zellen(z[i]).length === zellen(z[i + 1]).length) {
            schluss();
            const breite = zellen(z[i]).length;
            let html = "<tr>" + zellen(z[i]).map(x => '<th align="left">' + zeile(x, stil) + "</th>").join("") + "</tr>";
            for (i += 2; i < z.length && z[i].includes("|") && z[i].trim() !== ""; i++) {
                const r = zellen(z[i]);
                html += "<tr>";
                for (let k = 0; k < breite; k++)
                    html += "<td>" + zeile(r[k] || "", stil) + "</td>";
                html += "</tr>";
            }
            i--;
            aus.push({ art: "tabelle", html: '<table cellspacing="0" cellpadding="5">' + html + "</table>" });
        } else {
            absatz.push(z[i].trim());
        }
    }
    schluss();
    return aus;
}

// Adresse so zeigen, dass ähnlich aussehende fremde Buchstaben und unsichtbare Zeichen auffallen.
function lesbar(kodiert) {
    try {
        const ziel = decodeURIComponent(kodiert);
        return /^https?:\/\/[^\s"<>\\]+$/i.test(ziel) ? encodeURI(ziel).replace(/%25([0-9a-f]{2})/gi, "%$1") : "";
    } catch (e) {
        return "";
    }
}
