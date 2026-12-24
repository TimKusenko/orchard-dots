.pragma library
// Schreiben ohne Markdown-Gefühl: Färbung über der Schreibfläche, Formatknöpfe, Titel aus der ersten Zeile.
// Die Färbung ändert nur Farben, Hintergründe und Durchstreichen, nie Breiten: so liegt sie Zeichen für
// Zeichen genau über dem (unsichtbaren) Text der Schreibfläche, und der Cursor stimmt.

function weg(t) {
    return t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
}
function farbe(t, f) {
    return t === "" ? "" : '<span style="color:' + f + '">' + weg(t) + "</span>";
}

// Innerhalb einer Zeile: **fett**, `code`, [Text](Adresse), [[Verweis]], #schlagwort, ~~weg~~, ==markiert==
function innen(s, f) {
    const re = /(\*\*|__)(?=\S)(.+?)\1|`([^`]+)`|(\[\[)([^\]]+)(\]\])|(\[)([^\]]*)(\]\()([^)\s]*)(\))|(~~)(.+?)(~~)|(==)(.+?)(==)|(^|\s)(#[^\W\d_][\w/-]*)/g;
    let aus = "", i = 0, m;
    while ((m = re.exec(s)) !== null) {
        aus += farbe(s.slice(i, m.index), f.text);
        if (m[1])
            aus += farbe(m[1], f.leise) + '<span style="color:' + f.stark + '">' + weg(m[2]) + "</span>" + farbe(m[1], f.leise);
        else if (m[3] !== undefined)
            aus += farbe("`", f.leise) + '<span style="color:' + f.text + ";background-color:" + f.code + '">' + weg(m[3]) + "</span>" + farbe("`", f.leise);
        else if (m[4])
            aus += farbe(m[4], f.leise) + farbe(m[5], f.akzent) + farbe(m[6], f.leise);
        else if (m[7])
            aus += farbe(m[7], f.leise) + farbe(m[8], f.akzent) + farbe(m[9] + m[10] + m[11], f.leise);
        else if (m[12])
            aus += farbe(m[12], f.leise) + '<span style="color:' + f.leise + ';text-decoration:line-through">' + weg(m[13]) + "</span>" + farbe(m[14], f.leise);
        else if (m[15])
            aus += farbe(m[15], f.leise) + '<span style="color:' + f.text + ";background-color:" + f.mark + '">' + weg(m[16]) + "</span>" + farbe(m[17], f.leise);
        else
            aus += farbe(m[18], f.text) + farbe(m[19], f.akzent);
        i = re.lastIndex;
    }
    return aus + farbe(s.slice(i), f.text);
}

// Ganzer Text → HTML für die Färbung. f: { text, leise, akzent, stark, code, mark, unsichtbar }
function markiere(text, f) {
    const z = String(text).split("\n");
    const aus = [];
    let zaun = null, kopf = z[0] === "---" && z.indexOf("---", 1) > 0 ? z.indexOf("---", 1) : -1;
    for (let i = 0; i < z.length; i++) {
        const s = z[i];
        let h = "", m;
        if (i <= kopf) // Kopfdaten (YAML)
            h = farbe(s, f.leise);
        else if (zaun !== null) {
            h = '<span style="color:' + f.text + ";background-color:" + f.code + '">' + weg(s) + "</span>";
            if (new RegExp("^\\s*" + zaun + "\\s*$").test(s))
                zaun = null;
        } else if ((m = /^\s{0,12}(`{3,}|~{3,})/.exec(s))) {
            zaun = m[1][0] === "`" ? "`{" + m[1].length + ",}" : "~{" + m[1].length + ",}";
            h = '<span style="color:' + f.leise + ";background-color:" + f.code + '">' + weg(s) + "</span>";
        } else if ((m = /^(\s{0,3}#{1,6}\s+)(.*)$/.exec(s)))
            h = farbe(m[1], f.leise) + '<span style="color:' + f.stark + '">' + weg(m[2]) + "</span>";
        else if ((m = /^(\s*[-*+]\s+\[)([ xX])(\]\s?)(.*)$/.exec(s))) {
            // Das Kästchen zeichnet die App darüber; die Zeichen bleiben unsichtbar an ihrem Platz.
            const an = m[2] !== " ";
            h = farbe(m[1] + m[2] + m[3], f.unsichtbar) + (an ? '<span style="color:' + f.leise + ';text-decoration:line-through">' + weg(m[4]) + "</span>" : innen(m[4], f));
        } else if ((m = /^(\s*)([-*+]|\d{1,9}[.)])(\s+)(.*)$/.exec(s)))
            h = farbe(m[1], f.text) + farbe(m[2], f.akzent) + farbe(m[3], f.text) + innen(m[4], f);
        else if ((m = /^(\s{0,3}>\s?)(.*)$/.exec(s)))
            h = farbe(m[1], f.akzent) + farbe(m[2], f.leise);
        else if (/^\s{0,3}([-*_])(\s*\1){2,}\s*$/.test(s))
            h = farbe(s, f.leise);
        else
            h = innen(s, f);
        aus.push('<p style="margin:0;white-space:pre-wrap">' + (h || "&#8203;") + "</p>");
    }
    return aus.join("");
}

// Aufgaben mit Lage im Text: [{ zeile, von (Anfang der Marke), bis (nach „]“), stelle (Zeichen im Kästchen), an }]
function aufgaben(text) {
    const l = [];
    let pos = 0, zaun = false;
    const z = String(text).split("\n");
    for (let i = 0; i < z.length; i++) {
        const s = z[i];
        if (/^\s{0,12}(`{3,}|~{3,})/.test(s))
            zaun = !zaun;
        const m = !zaun && /^(\s*)([-*+]\s+\[)([ xX])\]/.exec(s);
        if (m)
            l.push({ zeile: i, von: pos + m[1].length, bis: pos + m[0].length, stelle: pos + m[1].length + m[2].length, an: m[3] !== " " });
        pos += s.length + 1;
    }
    return l;
}

// Zeile, in der pos steht: { von, bis, text }
function zeileBei(text, pos) {
    const von = text.lastIndexOf("\n", pos - 1) + 1;
    const ende = text.indexOf("\n", pos);
    const bis = ende < 0 ? text.length : ende;
    return { von: von, bis: bis, text: text.slice(von, bis) };
}

// Formatknopf für die Zeile mit dem Cursor: art = titel | liste | aufgabe. Schaltet um und ersetzt
// eine andere Marke. → { von, bis, neu } (nur diese Zeile; so bleibt Rückgängig erhalten)
function zeilenArt(text, pos, art) {
    const z = zeileBei(text, pos);
    const m = /^(\s*)(#{1,6}\s+|[-*+]\s+\[[ xX]\]\s+|[-*+]\s+|\d{1,9}[.)]\s+)?(.*)$/.exec(z.text);
    const einzug = m[1], marke = m[2] || "", rest = m[3];
    const ist = /^#/.test(marke) ? "titel" : /\[/.test(marke) ? "aufgabe" : marke !== "" ? "liste" : "";
    const neu = ist === art ? "" : { titel: "## ", liste: "- ", aufgabe: "- [ ] " }[art];
    return { von: z.von, bis: z.bis, neu: (art === "titel" ? "" : einzug) + neu + rest };
}

// Fett um die Auswahl (oder ein leeres Paar am Cursor); schon fett → Sterne weg.
// → { von, bis, neu, auswahlVon, auswahlBis }
function fett(text, a, b) {
    if (a > b)
        [a, b] = [b, a];
    if (text.slice(a - 2, a) === "**" && text.slice(b, b + 2) === "**")
        return { von: a - 2, bis: b + 2, neu: text.slice(a, b), auswahlVon: a - 2, auswahlBis: b - 2 };
    const t = text.slice(a, b);
    if (/^\*\*[\s\S]*\*\*$/.test(t) && t.length >= 4)
        return { von: a, bis: b, neu: t.slice(2, -2), auswahlVon: a, auswahlBis: b - 4 };
    return { von: a, bis: b, neu: "**" + t + "**", auswahlVon: a + 2, auswahlBis: b + 2 };
}

// Titel aus der ersten Zeile mit Inhalt, ohne Markdown-Zeichen, höchstens 80 Zeichen.
function titelAus(text) {
    let z = String(text).split("\n");
    if (z[0] === "---" && z.indexOf("---", 1) > 0)
        z = z.slice(z.indexOf("---", 1) + 1);
    for (let s of z) {
        s = s.replace(/^\s*(#{1,6}\s+|[-*+]\s+(\[[ xX]\]\s+)?|\d{1,9}[.)]\s+|>\s?)/, "").replace(/\[\[([^\]|]*)\|?([^\]]*)\]\]/g, (_, a, b) => b || a).replace(/\[([^\]]*)\]\([^)]*\)/g, "$1").replace(/[*_~`=]/g, "").replace(/[\\/:*?"<>|#^\[\]]/g, " ").replace(/\s+/g, " ").trim();
        if (s !== "")
            return s.length > 80 ? s.slice(0, 80).replace(/\s+\S*$/, "") || s.slice(0, 80) : s;
    }
    return "";
}

// Von der App vergebene Namen („Neue Notiz 3“): die darf die erste Zeile ersetzen.
function autoName(titel) {
    return /^(Neue Notiz|New note)( \d+)?$/.test(String(titel));
}

// Verweis an der Stelle pos (Strg+Klick beim Schreiben): „notiz:Name“, eine Adresse oder "".
function verweisBei(text, pos) {
    const z = zeileBei(text, pos), i = pos - z.von;
    const re = /\[\[([^\]|]+?)(?:\|[^\]]*)?\]\]|\[[^\]]*\]\(([^)\s]+)\)|(https?:\/\/[^\s)>\]]+)/g;
    let m;
    while ((m = re.exec(z.text)) !== null)
        if (i >= m.index && i <= m.index + m[0].length)
            return m[1] ? "notiz:" + encodeURIComponent(m[1]) : (m[2] || m[3]);
    return "";
}

// Vorschau für die Liste: Text ohne Markdown-Zeichen und ohne Überschriften; ist die erste Zeile
// der Name der Notiz, fängt die Vorschau danach an (wie bei orchard-notizen).
function vorschau(text, titel) {
    let z = String(text).split("\n");
    if (z[0] === "---" && z.indexOf("---", 1) > 0)
        z = z.slice(z.indexOf("---", 1) + 1);
    z = z.map(s => s.trim()).filter(s => s !== "");
    if (z.length > 0 && z[0].toLowerCase() === String(titel).toLowerCase())
        z = z.slice(1);
    return z.filter(s => !/^(#{1,6}\s|```|~~~|---+$|\|)/.test(s)).map(s => s.replace(/^([-*+]|\d+[.)])\s+(\[[ xX]\]\s+)?/, "").replace(/^>\s?/, "").replace(/\[\[([^\]|]*)\|?([^\]]*)\]\]/g, (_, a, b) => b || a).replace(/\[([^\]]*)\]\([^)]*\)/g, "$1").replace(/[*_~`]/g, "")).join(" ").slice(0, 200);
}
