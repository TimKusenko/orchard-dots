// Läuft mit node hinter orchard/apps/notizen/Schreiben.js (siehe notizen_test.sh).
const fehler = [];
function gleich(name, ist, soll) {
    if (JSON.stringify(ist) !== JSON.stringify(soll))
        fehler.push(name + ": " + JSON.stringify(ist) + " statt " + JSON.stringify(soll));
}
const f = { text: "T", leise: "L", akzent: "A", stark: "S", code: "C", mark: "M", unsichtbar: "U" };
// Die Färbung behält jedes Zeichen: ohne Tags und Entitäten ist es wieder derselbe Text.
const probe = "# Einkauf\n\n- [ ] Milch & <Brot>\n- [x] **fertig**\n1. eins `x`\n> Zitat\n```\ncode # kein Titel\n```\n[[Plan|Mein Plan]] und [Netz](https://a.b) #urlaub\t~~weg~~ ==hell==";
const html = markiere(probe, f);
const zurueck = html.split("</p>").filter(x => x !== "").map(p => p.replace(/<[^>]+>/g, "").replace(/&#8203;/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&amp;/g, "&"));
gleich("Färbung behält den Text", zurueck.join("\n"), probe);
gleich("Kästchen-Zeichen unsichtbar", /color:U">- \[ \] </.test(html), true);
gleich("Erledigtes durchgestrichen", html.includes('line-through">**fertig**'), true);
gleich("Code-Zaun färbt keine Titel", html.includes('color:S">kein Titel'), false);
gleich("Schlagwort im Akzent", html.includes('color:A">#urlaub'), true);
// Aufgaben mit Lage
const t = "x\n- [ ] a\n  * [X] b\n```\n- [ ] nicht\n```";
gleich("aufgaben", aufgaben(t), [{ zeile: 1, von: 2, bis: 7, stelle: 5, an: false }, { zeile: 2, von: 12, bis: 17, stelle: 15, an: true }]);
// Formatknöpfe
gleich("Liste an", zeilenArt("a\nWort", 3, "liste"), { von: 2, bis: 6, neu: "- Wort" });
gleich("Liste aus", zeilenArt("- Wort", 0, "liste"), { von: 0, bis: 6, neu: "Wort" });
gleich("Liste → Aufgabe", zeilenArt("  - Wort", 4, "aufgabe"), { von: 0, bis: 8, neu: "  - [ ] Wort" });
gleich("Aufgabe → Titel", zeilenArt("- [x] Wort", 2, "titel"), { von: 0, bis: 10, neu: "## Wort" });
gleich("Titel aus", zeilenArt("## Wort", 1, "titel"), { von: 0, bis: 7, neu: "Wort" });
gleich("fett an", fett("ein Wort", 4, 8), { von: 4, bis: 8, neu: "**Wort**", auswahlVon: 6, auswahlBis: 10 });
gleich("fett aus (innen)", fett("ein **Wort**", 6, 10), { von: 4, bis: 12, neu: "Wort", auswahlVon: 4, auswahlBis: 8 });
gleich("fett aus (ganz)", fett("ein **Wort**", 4, 12), { von: 4, bis: 12, neu: "Wort", auswahlVon: 4, auswahlBis: 8 });
gleich("fett leer", fett("ab", 1, 1), { von: 1, bis: 1, neu: "****", auswahlVon: 3, auswahlBis: 3 });
// Titel aus der ersten Zeile
gleich("titel", titelAus("\n\n# Einkauf für **Samstag**\nMilch"), "Einkauf für Samstag");
gleich("titel ohne Kopfdaten", titelAus("---\ntags: [a]\n---\n- [ ] Ruf: Oma an?"), "Ruf Oma an");
gleich("titel leer", titelAus("  \n"), "");
gleich("titel lang", titelAus("Wort ".repeat(30)).length <= 80, true);
gleich("autoName", [autoName("Neue Notiz"), autoName("Neue Notiz 12"), autoName("New note 2"), autoName("Neue Notizen")], [true, true, true, false]);
gleich("verweis", [verweisBei("a [[Plan|P]] b", 4), verweisBei("x [Netz](https://a.b) y", 5), verweisBei("geh https://c.d/e. jetzt", 8), verweisBei("nichts", 2)], ["notiz:Plan", "https://a.b", "https://c.d/e.", ""]);
gleich("vorschau", [vorschau("# Einkauf\n\n- [ ] **Milch**\n", "Einkauf"), vorschau("Ideen\nmehr [[Schlaf|schlafen]]", "Ideen"), vorschau("Plan für heute", "Plan")], ["Milch", "mehr schlafen", "Plan für heute"]);
console.log(fehler.length ? fehler.join("\n") : "gut");
