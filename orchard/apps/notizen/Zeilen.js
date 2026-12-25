.pragma library
// Reine Textarbeit der Notizen: Datei ↔ Schreibfläche, Listen fortsetzen, Konflikt-Namen.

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

// Name der Konflikt-Kopie neben pfad: „Plan (Konflikt 2026-12-21 10-15-30).md“, bei Bedarf mit Zähler.
function konfliktName(pfad, wann, wort, n) {
    const i = pfad.lastIndexOf("."), stamm = i > pfad.lastIndexOf("/") ? pfad.slice(0, i) : pfad, endung = i > pfad.lastIndexOf("/") ? pfad.slice(i) : ".md";
    const z = d => String(d).padStart(2, "0");
    const zeit = wann.getFullYear() + "-" + z(wann.getMonth() + 1) + "-" + z(wann.getDate()) + " " + z(wann.getHours()) + "-" + z(wann.getMinutes()) + "-" + z(wann.getSeconds());
    return stamm + " (" + wort + " " + zeit + (n > 1 ? " " + n : "") + ")" + endung;
}
