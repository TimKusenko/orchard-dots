.pragma library
// Kleine Textarbeit der Notizen: Name aus der ersten Zeile, Verweise, Vorschau für die Liste.
// Die Formatierung beim Schreiben macht Editor.js.

// Zeile, in der pos steht: { von, bis, text }
function zeileBei(text, pos) {
    const von = text.lastIndexOf("\n", pos - 1) + 1;
    const ende = text.indexOf("\n", pos);
    const bis = ende < 0 ? text.length : ende;
    return { von: von, bis: bis, text: text.slice(von, bis) };
}

// Titel aus der ersten Zeile mit Inhalt, ohne Markdown-Zeichen, höchstens 80 Zeichen.
function titelAus(text) {
    let z = String(text).split("\n");
    if (z[0] === "---" && z.indexOf("---", 1) > 0)
        z = z.slice(z.indexOf("---", 1) + 1);
    for (let s of z) {
        s = s.replace(/<\/?(u|ins|span|mark|details|summary)\b[^>]*>/g, "").replace(/^\s*(#{1,6}\s+|[-*+]\s+(\[[ xX]\]\s+)?|\d{1,9}[.)]\s+|>\s?)/, "").replace(/\[\[([^\]|]*)\|?([^\]]*)\]\]/g, (_, a, b) => b || a).replace(/\[([^\]]*)\]\([^)]*\)/g, "$1").replace(/[*_~`=]/g, "").replace(/[\\/:*?"<>|#^\[\]]/g, " ").replace(/\s+/g, " ").trim();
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
    return z.filter(s => !/^(#{1,6}\s|```|~~~|---+$|\|)/.test(s)).map(s => s.replace(/<\/?(u|ins|span|mark|details|summary)\b[^>]*>/g, "")).filter(s => s.trim() !== "" && !/^\s*([-*+]|\d+[.)])(\s+\[[ xX]\])?\s*$/.test(s)).map(s => s.replace(/^([-*+]|\d+[.)])\s+(\[[ xX]\]\s+)?/, "").replace(/^>\s?/, "").replace(/\[\[([^\]|]*)\|?([^\]]*)\]\]/g, (_, a, b) => b || a).replace(/\[([^\]]*)\]\([^)]*\)/g, "$1").replace(/[*_~`]/g, "")).join(" ").slice(0, 200);
}

// Suchwörter in einem Vorschautext hervorheben (für Text.StyledText): alles andere wird maskiert.
function markiere(text, frage, farbe) {
    const esc = s => s.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;");
    const worte = String(frage || "").toLowerCase().split(/\s+/).filter(w => w !== "");
    const t = String(text || "");
    if (worte.length === 0)
        return esc(t);
    const klein = t.toLowerCase(), an = new Array(t.length).fill(false);
    for (const w of worte)
        for (let i = klein.indexOf(w); i >= 0; i = klein.indexOf(w, i + w.length))
            for (let k = i; k < i + w.length; k++)
                an[k] = true;
    let aus = "", i = 0;
    while (i < t.length) {
        let j = i;
        while (j < t.length && an[j] === an[i])
            j++;
        aus += an[i] ? "<b><font color=\"" + farbe + "\">" + esc(t.slice(i, j)) + "</font></b>" : esc(t.slice(i, j));
        i = j;
    }
    return aus;
}
