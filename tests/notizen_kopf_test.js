// Wird hinter Kopf.js gehängt (ohne .pragma) – prüft Lesen und Setzen der Kopfdaten.
function gleich(a, b, was) {
    if (JSON.stringify(a) !== JSON.stringify(b))
        throw new Error(was + ": " + JSON.stringify(a) + " ≠ " + JSON.stringify(b));
}
const md = "---\nsymbol: 🚀\nstatus: offen\n---\n# Plan\n";
const k = lies(md);
gleich(k.eigen.symbol, "🚀", "Symbol");
gleich(k.reihe, ["symbol", "status"], "Reihenfolge");
gleich(k.ende, md.indexOf("# Plan"), "Ende der Kopfdaten");
let r = setze(md, "status", "fertig");
gleich(r.neu + md.slice(r.bis), "---\nsymbol: 🚀\nstatus: fertig\n---\n# Plan\n", "ändern");
r = setze(md, "status", "");
gleich(r.neu + md.slice(r.bis), "---\nsymbol: 🚀\n---\n# Plan\n", "entfernen");
r = setze("---\nstatus: x\n---\nText", "status", "");
gleich(r.neu + "---\nstatus: x\n---\nText".slice(r.bis), "Text", "letzte entfernt → Kopf weg");
r = setze("Nur Text\n", "symbol", "📌");
gleich(r.neu + "Nur Text\n", "---\nsymbol: 📌\n---\nNur Text\n", "neu anlegen");
r = setze(md, "neu", "", true);
gleich(r.neu.indexOf("\nneu:\n") > 0, true, "leer stehen lassen");
gleich(setze(md, "zeit", "10:30").neu.indexOf('zeit: "10:30"') > 0, true, "Doppelpunkt in Anführung");
gleich(gueltig("status") && !gueltig("a:b") && !gueltig(""), true, "gültige Namen");
gleich(symbole().length > 20, true, "Symbolliste");
console.log("gut");
