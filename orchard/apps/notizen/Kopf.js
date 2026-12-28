.pragma library

// Kopfdaten einer Notiz (YAML-Zeilen zwischen „---“ am Anfang, wie in Obsidian): Symbol, Titelbild und
// freie Eigenschaften. Gelesen und geschrieben wird nur dieser Bereich, der Rest bleibt Zeichen für Zeichen.
// Gleiche Regeln wie kopfdaten()/kopf_setzen() in bin/orchard-notizen.

const SCHLUESSEL = /^[A-Za-zÄÖÜäöüß_][\wÄÖÜäöüß -]{0,39}$/;

// → { ende: Länge des Kopfbereichs samt abschließendem Zeilenumbruch (0 = keiner), eigen: {…}, reihe: [Schlüssel] }
function lies(md) {
    const t = String(md);
    const m = /^---\n([\s\S]*?)\n---(?:\n|$)/.exec(t);
    if (!m)
        return { ende: 0, eigen: {}, reihe: [] };
    const eigen = {}, reihe = [];
    let letzter = null;
    for (const z of m[1].split("\n").slice(0, 60)) {
        const k = /^([^:#\s][^:]{0,39}):\s*(.*)$/.exec(z);
        if (k && SCHLUESSEL.test(k[1].trim())) {
            letzter = k[1].trim();
            if (!(letzter in eigen))
                reihe.push(letzter);
            eigen[letzter] = k[2].trim().replace(/^["']|["']$/g, "").slice(0, 300);
        } else if (letzter !== null && /^\s+-\s*(.+)$/.test(z)) {
            const w = /^\s+-\s*(.+)$/.exec(z)[1].trim().replace(/^["']|["']$/g, "");
            eigen[letzter] = (eigen[letzter] ? eigen[letzter] + ", " : "") + w;
        }
    }
    return { ende: m[0].length, eigen: eigen, reihe: reihe };
}

function gueltig(schluessel) {
    return SCHLUESSEL.test(String(schluessel).trim());
}

function _wert(w) {
    w = String(w).replace(/\n/g, " ").trim();
    if (w !== "" && /[:#\[\]{}]|^[-'"]/.test(w) && !/^\[.*\]$/.test(w))
        w = '"' + w.replace(/\\/g, "\\\\").replace(/"/g, '\\"') + '"';
    return w;
}

// Neuer Kopfbereich (Text) für md, wenn schluessel = wert gesetzt wird („“ entfernt ihn).
// → { von: 0, bis: alte Kopflänge, neu: neuer Kopftext }
// leer: die Eigenschaft bleibt ohne Wert stehen („status:“), statt zu verschwinden
function setze(md, schluessel, wert, leer) {
    const t = String(md), k = String(schluessel).trim(), w = _wert(wert);
    const m = /^---\n([\s\S]*?)\n---(?:\n|$)/.exec(t);
    const bleibt = w !== "" || leer === true;
    const zeile = w === "" ? k + ":" : k + ": " + w;
    if (!m)
        return { von: 0, bis: 0, neu: !bleibt ? "" : "---\n" + zeile + "\n---\n" };
    const zeilen = m[1].split("\n"), neu = [];
    let gefunden = false;
    for (let i = 0; i < zeilen.length; i++) {
        const z = zeilen[i], s = /^([^:#\s][^:]{0,39}):/.exec(z);
        if (s && s[1].trim() === k) {
            gefunden = true;
            while (i + 1 < zeilen.length && /^\s+-/.test(zeilen[i + 1]))
                i++;
            if (bleibt)
                neu.push(zeile);
            continue;
        }
        neu.push(z);
    }
    if (!gefunden && bleibt)
        neu.push(zeile);
    const ende = m[0].endsWith("\n") ? "\n" : (t.length > m[0].length ? "\n" : "");
    if (neu.filter(z => z.trim() !== "").length === 0)
        return { von: 0, bis: m[0].length, neu: "" };
    return { von: 0, bis: m[0].length, neu: "---\n" + neu.join("\n") + "\n---" + (m[0].endsWith("\n") ? "\n" : ende) };
}

// Zeichen für das Seitensymbol
function symbole() {
    return ["📄", "📝", "📘", "📗", "📕", "📒", "🗂️", "📁", "📌", "⭐", "💡", "✅", "🎯", "🚀", "🧠", "📅", "🗓️", "⏰", "🏠", "💼",
        "💰", "📈", "🛒", "🍳", "🏃", "🏋️", "🧘", "❤️", "🎵", "🎬", "📷", "✈️", "🌍", "🌱", "🔧", "💻", "🔒", "🎓", "📚", "✍️",
        "🧪", "🎨", "🐾", "☕", "🔥", "🌙", "☀️", "⚡", "🎉", "🧩"];
}
