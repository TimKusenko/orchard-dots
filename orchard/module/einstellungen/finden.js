.pragma library

// Reine Rechnungen für die Einstellungen (getestet in tests/optik_test.sh).

// Ausgabe von fc-list --format '%{family[0]}\t%{style[0]}\t%{spacing}\n' nach Familie bündeln.
// Ergebnis: [{ name, stile, fest }], fest = mindestens ein Schnitt mit fester Breite (100) oder doppelter (90).
function schriften(text) {
    const m = {};
    for (const zeile of String(text).split("\n")) {
        const t = zeile.split("\t");
        const name = (t[0] || "").trim();
        // Versteckte Familien (mit Punkt) sind nur für Programme gedacht.
        if (name === "" || name[0] === ".")
            continue;
        const f = m[name] || (m[name] = { name: name, stile: {}, fest: false });
        f.stile[(t[1] || "").trim() || "Regular"] = true;
        if (t[2] === "100" || t[2] === "90")
            f.fest = true;
    }
    return Object.keys(m).sort((a, b) => a.toLowerCase() < b.toLowerCase() ? -1 : a.toLowerCase() > b.toLowerCase() ? 1 : 0).map(k => ({ name: k, stile: Object.keys(m[k].stile).length, fest: m[k].fest }));
}

// Schriften nach Text filtern; nurFest: nur feste Breite. Die gewählte bleibt immer drin.
function filtere(liste, frage, nurFest, gewaehlt) {
    const f = falte(frage);
    return liste.filter(s => s.name === gewaehlt || (!nurFest || s.fest) && (f === "" || falte(s.name).indexOf(f) >= 0));
}

// Kleinschreibung ohne Umlaut-Unterschiede: „Größe" findet man mit „grosse" und „große".
function falte(t) {
    return String(t ?? "").toLowerCase().replace(/ß/g, "ss").replace(/ä/g, "a").replace(/ö/g, "o").replace(/ü/g, "u").replace(/[„“"”]/g, "").trim();
}

// Ein Suchwort in seinen Schreibweisen: „groesse“ steht auch für „größe“ (gefaltet „grosse“).
function _formen(w) {
    const u = w.replace(/ae/g, "a").replace(/oe/g, "o").replace(/ue/g, "u");
    return u !== w ? [w, u] : [w];
}
function _finde(text, w) {
    for (const f of _formen(w))
        if (text.indexOf(f) >= 0)
            return f;
    return null;
}

// Sucht in allen Seiten: Titel, Hilfetext, Auswahlwerte und Zwischenüberschrift, deutsch und englisch.
// Jedes Wort der Frage muss irgendwo vorkommen. Ergebnis: Seiten mit ihren Treffern, beste zuerst:
// [{ seite, de, en, symbol, punkte: [punkt + { seite }] }]
function suche(seiten, frage) {
    const woerter = falte(frage).split(/\s+/).filter(w => w !== "");
    if (woerter.length === 0)
        return [];
    const gruppen = [];
    for (const s of seiten) {
        const treffer = [];
        let kopf = null;
        for (const p of s.punkte) {
            if (p.art === "gruppe") {
                kopf = p;
                continue;
            }
            const titel = falte((p.de ?? "") + " " + (p.en ?? ""));
            const rest = [p.hde, p.hen, kopf?.de, kopf?.en, s.de, s.en].concat((p.werte ?? []).map(w => w[1] + " " + w[2])).map(falte).join(" ");
            let rang = 0;
            for (const w of woerter) {
                const t = _finde(titel, w);
                if (t !== null)
                    rang += (" " + titel).indexOf(" " + t) >= 0 ? 3 : 2;
                else if (_finde(rest, w) !== null)
                    rang += 1;
                else {
                    rang = 0;
                    break;
                }
            }
            if (rang > 0)
                treffer.push({ rang: rang, nr: treffer.length, punkt: Object.assign({ seite: s.id, _kopf: kopf ? [kopf.de, kopf.en] : null }, p) });
        }
        if (treffer.length > 0) {
            // Bei Gleichstand bleibt die Reihenfolge der Seite (sort ist in Qt nicht stabil).
            treffer.sort((a, b) => b.rang - a.rang || a.nr - b.nr);
            gruppen.push({ rang: treffer[0].rang, seite: s.id, de: s.de, en: s.en, symbol: s.symbol, punkte: treffer.map(t => t.punkt) });
        }
    }
    // Stabil nach dem besten Treffer: bei Gleichstand bleibt die Reihenfolge der Seitenleiste.
    return gruppen.map((g, i) => [g, i]).sort((a, b) => b[0].rang - a[0].rang || a[1] - b[1]).map(x => x[0]);
}

// Ein Zeichen so falten wie falte(), aber ohne trim: ein Zeichen kann zu zwei werden (ß → ss) oder ganz wegfallen („).
function _falteZeichen(c) {
    return /[„“"”]/.test(c) ? "" : c.toLowerCase().replace(/ß/g, "ss").replace(/ä/g, "a").replace(/ö/g, "o").replace(/ü/g, "u");
}

// Wo die Wörter der Frage im Originaltext stehen: [[von, bis], …] (bis exklusiv), sortiert und zusammengefasst.
// Gefaltet verglichen, also findet „grosse“ auch „Größe“ und markiert dort genau „Größe“.
function stellen(text, frage) {
    text = String(text ?? "");
    const woerter = falte(frage).split(/\s+/).filter(w => w !== "");
    if (woerter.length === 0 || text === "")
        return [];
    let flach = "";
    const her = []; // her[i]: Stelle im Original für das i-te gefaltete Zeichen
    for (let i = 0; i < text.length; i++) {
        const f = _falteZeichen(text[i]);
        for (let k = 0; k < f.length; k++) {
            flach += f[k];
            her.push(i);
        }
    }
    const roh = [];
    for (const wort of woerter) {
        for (const w of _formen(wort)) {
            let ab = flach.indexOf(w);
            while (ab >= 0) {
                roh.push([her[ab], her[ab + w.length - 1] + 1]);
                ab = flach.indexOf(w, ab + w.length);
            }
        }
    }
    roh.sort((a, b) => a[0] - b[0] || a[1] - b[1]);
    const l = [];
    for (const r of roh) {
        if (l.length > 0 && r[0] <= l[l.length - 1][1])
            l[l.length - 1][1] = Math.max(l[l.length - 1][1], r[1]);
        else
            l.push(r.slice());
    }
    return l;
}

function _html(t) {
    return t.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;").replace(/"/g, "&quot;");
}

// Text für Text.StyledText: Treffer fett in der Farbe, alles andere sicher maskiert.
function markiere(text, frage, farbe) {
    text = String(text ?? "");
    const st = stellen(text, frage);
    if (st.length === 0)
        return _html(text);
    let aus = "", bei = 0;
    for (const [von, bis] of st) {
        aus += _html(text.slice(bei, von)) + "<b><font color=\"" + farbe + "\">" + _html(text.slice(von, bis)) + "</font></b>";
        bei = bis;
    }
    return aus + _html(text.slice(bei));
}

// Alle Einstellungen, die vom Standard abweichen, nach Seite gebündelt wie suche():
// eigen(name) sagt, ob ein Wert geändert ist. Reihenfolge wie in der Seitenleiste.
function geaendert(seiten, eigen) {
    const gruppen = [];
    for (const s of seiten) {
        const punkte = [];
        let kopf = null;
        for (const p of s.punkte) {
            if (p.art === "gruppe")
                kopf = p;
            else if (p.w && eigen(p.w))
                punkte.push(Object.assign({ seite: s.id, _kopf: kopf ? [kopf.de, kopf.en] : null }, p));
        }
        if (punkte.length > 0)
            gruppen.push({ seite: s.id, de: s.de, en: s.en, symbol: s.symbol, punkte: punkte });
    }
    return gruppen;
}

// Die Vorgabe einer Zeile in Worten, [de, en] oder null (wenn sie sich nicht kurz sagen lässt).
function vorgabeText(p, v) {
    if (v === undefined || v === null)
        return null;
    if (p.art === "schalter")
        return v === true ? ["An", "On"] : ["Aus", "Off"];
    if (p.art === "wahl") {
        const w = (p.werte ?? []).find(x => x[0] === v);
        return w ? [w[1], w[2]] : null;
    }
    if (p.art === "regler" && typeof v === "number") {
        const e = p.einheit ? " " + p.einheit : "";
        return [String(v).replace(".", ",") + e, String(v) + e];
    }
    if (p.art === "farbe" || p.art === "text" || p.art === "schrift")
        return v === "" ? ["leer", "empty"] : [String(v), String(v)];
    return null;
}
