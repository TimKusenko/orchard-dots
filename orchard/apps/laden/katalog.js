.pragma library
// Rechnen über den Katalog (orchard-laden index): Zeilen sind Felder-Listen, damit 4000+ Programme klein bleiben.
// Hier stehen nur reine Funktionen (ohne Qt), damit tests/laden_test.sh sie mit node prüfen kann.

// Spaltennummern aus der Felderliste des Katalogs: { id: 0, name: 1, … }
function spalten(felder) {
    const p = {};
    (felder || []).forEach((f, i) => p[f] = i);
    return p;
}

// Zeile → Eintrag, wie ihn Karte, Zeile und Detailseite kennen. da: ob installiert (Menge aus „start“).
function eintrag(z, p, paketeDa, flatpaksDa) {
    const quelle = z[p.quelle];
    const bild = z[p.bild] || "";
    const paket = z[p.paket];
    return {
        id: z[p.id],
        kennung: z[p.id],
        name: z[p.name],
        text: z[p.text],
        kat: z[p.kat],
        unter: z[p.unter],
        quelle: quelle,
        paket: paket,
        icon: z[p.icon] || "",
        bilddatei: bild.startsWith("/") ? bild : "",
        bildurl: bild.startsWith("https://") ? bild : "",
        pop: z[p.pop] || 0,
        sterne: z[p.sterne] || 0,
        stimmen: z[p.stimmen] || 0,
        neu: z[p.neu] || 0,
        groesse: z[p.groesse] || 0,
        ampel: z[p.ampel] || 0,
        grund: z[p.grund] || "",
        merk: z[p.merk] || "",
        fp: z[p.fp] || "",
        ram: z[p.ram] || 0,
        programm: true,
        da: quelle === "flatpak" ? !!(flatpaksDa && flatpaksDa[paket]) : !!(paketeDa && paketeDa[paket])
    };
}

// Kleingeschriebener Suchtext je Zeile (einmal nach dem Laden gebaut)
function heuhaufen(zeilen, p) {
    return zeilen.map(z => (z[p.name] + " " + z[p.paket] + " " + z[p.text] + " " + (z[p.worte] || "")).toLowerCase());
}

// Suche über den ganzen Katalog: alle Wörter müssen vorkommen; Name vor Paket vor Beschreibung, dann Beliebtheit.
function suche(zeilen, heu, p, frage, max) {
    const worte = String(frage || "").toLowerCase().split(/\s+/).filter(w => w.length > 0);
    if (worte.length === 0)
        return [];
    const erstes = worte[0];
    const treffer = [];
    for (let i = 0; i < zeilen.length; i++) {
        const h = heu[i];
        let alle = true;
        for (const w of worte)
            if (h.indexOf(w) < 0) {
                alle = false;
                break;
            }
        if (!alle)
            continue;
        const z = zeilen[i];
        const name = String(z[p.name]).toLowerCase();
        const paket = String(z[p.paket]).toLowerCase();
        let wert = z[p.pop] || 0;
        if (name === erstes || paket === erstes)
            wert += 1000;
        else if (name.startsWith(erstes))
            wert += 500;
        else if (name.indexOf(erstes) >= 0)
            wert += 250;
        else if (paket.indexOf(erstes) >= 0)
            wert += 120;
        treffer.push([wert, i]);
    }
    treffer.sort((a, b) => b[0] - a[0] || a[1] - b[1]);
    return treffer.slice(0, max || 60).map(t => zeilen[t[1]]);
}

// Sterne mit Vorsicht: wenige Stimmen ziehen zur Mitte (3,6), damit 1 × 5 Sterne nicht oben steht.
function bayes(sterne10, stimmen) {
    return ((sterne10 / 10) * stimmen + 3.6 * 8) / (stimmen + 8);
}

// art: beliebt | top | neu | name | passt
function sortiere(zeilen, p, art) {
    const l = zeilen.slice();
    if (art === "top")
        return l.filter(z => z[p.stimmen] >= 5).sort((a, b) => bayes(b[p.sterne], b[p.stimmen]) - bayes(a[p.sterne], a[p.stimmen]) || b[p.pop] - a[p.pop]);
    if (art === "neu")
        return l.filter(z => z[p.neu] > 0).sort((a, b) => b[p.neu] - a[p.neu]);
    if (art === "name")
        return l.sort((a, b) => String(a[p.name]).localeCompare(String(b[p.name])));
    if (art === "passt")
        return l.filter(z => String(z[p.merk]).indexOf("p") >= 0).sort((a, b) => (b[p.pop] + bayes(b[p.sterne], b[p.stimmen]) * 4) - (a[p.pop] + bayes(a[p.sterne], a[p.stimmen]) * 4));
    return l.sort((a, b) => b[p.pop] - a[p.pop]);
}

// Nur grüne Ampel („läuft gut bei dir“), wenn an
function nurGruen(zeilen, p, an) {
    return an ? zeilen.filter(z => !z[p.ampel]) : zeilen;
}

// Zeilen einer Kategorie (und Unterkategorie; "" = alle, "-" = ohne Unterkategorie)
function filtere(zeilen, p, kat, unter) {
    return zeilen.filter(z => (!kat || z[p.kat] === kat) && (!unter || (unter === "-" ? !z[p.unter] : z[p.unter] === unter)));
}

// Ampel → Farbname in Optik: gut (grün), vorsicht (gelb), warnung (rot)
function ampelFarbe(a) {
    return a === 2 ? "warnung" : a === 1 ? "vorsicht" : "gut";
}

// „4,3“ aus 43 (Schnitt × 10), deutsch mit Komma
function sterneText(sterne10, deutsch) {
    const t = (sterne10 / 10).toFixed(1);
    return deutsch ? t.replace(".", ",") : t;
}

// Bytes → „9 MB“ / „1,2 GB“ (dezimal, wie auf der Packung)
function groesseText(b, deutsch) {
    if (!b || b < 1000)
        return "";
    const stufen = [[1e9, "GB"], [1e6, "MB"], [1e3, "kB"]];
    for (const [g, n] of stufen)
        if (b >= g) {
            const w = b / g;
            const t = w < 10 ? w.toFixed(1) : w.toFixed(0);
            return (deutsch ? t.replace(".", ",") : t) + " " + n;
        }
    return "";
}

// Bereiche (Treiber, Schriften, Themes, Erweiterungen) haben statt der Ampel eine eigene Zeile
const BEREICHE = ["treiber", "schriften", "themes", "erweiterungen"];
function istBereich(e) {
    return !!e && BEREICHE.indexOf(e.kat) >= 0;
}

// Symbol je Bereich und Gruppe, wenn das Paket kein eigenes Programmsymbol hat
function bereichSymbol(kat, unter, gruppen) {
    if (kat === "treiber") {
        const g = (gruppen || []).find(x => x.id === unter);
        return g && g.symbol ? g.symbol : "memory";
    }
    if (kat === "themes")
        return ({ symbole: "interests", zeiger: "arrow_selector_tool", start: "login" })[unter] || "palette";
    return ({ schriften: "font_download", erweiterungen: "extension" })[kat] || "";
}

// Menge aus einer Liste: { name: true }
function menge(liste) {
    const m = {};
    (liste || []).forEach(x => m[x] = true);
    return m;
}
