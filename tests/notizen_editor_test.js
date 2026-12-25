// Läuft mit node hinter orchard/apps/notizen/Editor.js (siehe notizen_test.sh).
const fehler = [];
function gleich(name, ist, soll) {
    if (JSON.stringify(ist) !== JSON.stringify(soll))
        fehler.push(name + ": " + JSON.stringify(ist) + " statt " + JSON.stringify(soll));
}
const f = { text: "#111", leise: "#777", akzent: "#36f", code: "#eee", mark: "#ff0", fest: "Mono", groesse: 15, titel: [30, 24, 20, 17, 16, 15], bildH: { "a.png": 120 } };
// Text aus dem HTML zurückgewinnen, so wie ihn das TextEdit sieht: Absätze → \n
function rein(html) {
    return html.replace(/<p[^>]*><br \/><\/p>/g, "\u2029").replace(/<\/p>/g, "\u2029").replace(/<[^>]+>/g, "").replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&amp;/g, "&").replace(/\u2029$/, "").replace(/\u2029/g, "\n");
}
const probe = "---\ntags: [a]\n---\n# Einkauf **für** Samstag\n\n- [ ] Milch & <Brot>\n  - [x] **fertig** und *kursiv*\n1. eins `x < y`\n> Zitat mit [[Plan|Mein Plan]]\n```js\nconst a = \"**nicht fett**\";\n\n```\n| A | **B** |\n| --- | --- |\n| 1 | [Netz](https://a.b) |\n---\n![Bild](a.png)\nText mit ~~weg~~, ==hell==, #urlaub, https://c.d/e. und \\*kein\\* fett\n  zwei  Leer\tTab\u00a0nbsp   \n\n\nende";
const info = analysiere(probe);
gleich("Arten", info.map(x => x.art), ["kopf", "kopf", "kopf", "titel", "leer", "aufgabe", "aufgabe", "nummer", "zitat", "zaun", "code", "code", "zaun", "tabelle", "trenn", "tabelle", "linie", "bild", "absatz", "absatz", "leer", "leer", "absatz"]);
gleich("Tabellenkopf", [info[13].kopf, info[15].kopf, info[13].rohr], [true, undefined, [0, 4, 12]]);
gleich("Tabellenstriche nur am Cursor", [zeileHtml("| a | b |", info[13], 0, -1, f).html.includes("color:transparent;\">|"), zeileHtml("| a | b |", info[13], 0, 2, f).html.includes("color:transparent;\">|")], [true, false]);
gleich("Deko kennt die Spalten", deko(info)[5].rohr, [0, 4, 12]);
gleich("Aufgabe", [info[6].ebene, info[6].an, info[6].marke, info[6].stelle], [1, true, 8, 5]);
// Kernregel: das HTML enthält genau die Zeichen des Markdowns – bei jeder Cursorstelle
for (const c of [-1, 0, 25, 30, 60, 100, 140, 200, probe.length]) {
    const h = dokument(probe, info, c, f);
    gleich("Rundreise bei Cursor " + c, rein(h.replace(KOPF, "")), probe);
}
gleich("Kopf-Absatz vorn", dokument("a", analysiere("a"), -1, f).startsWith(KOPF), true);
// Stückweise ersetzen: Platzhalter + Zeilen
const anf = anfaenge(probe);
gleich("anfaenge/zeileVon", [anf.length, zeileVon(anf, 0), zeileVon(anf, anf[5]), zeileVon(anf, anf[5] - 1), zeileVon(anf, probe.length)], [23, 0, 5, 4, 22]);
gleich("Stück", rein(stueck(probe, info, anf, 5, 6, -1, f)), "\u200b\n" + probe.split("\n").slice(5, 7).join("\n"));
// Verstecken und Aufdecken
const z3 = probe.split("\n")[3];
const zu = zeileHtml(z3, info[3], anf[3], -1, f), auf = zeileHtml(z3, info[3], anf[3], anf[3] + 13, f);
gleich("Marken versteckt", (zu.html.match(/font-size:0.1pt;color:transparent/g) || []).length, 3);
gleich("fett aufgedeckt", auf.aktiv, String(anf[3] + 10));
gleich("Titel-Marke beim Cursor am Anfang", zeileHtml(z3, info[3], anf[3], anf[3], f).aktiv, "t");
gleich("Titelgröße", zu.html.includes("font-size:30px;font-weight:700;"), true);
gleich("Code nicht formatiert", zeileHtml(probe.split("\n")[10], info[10], 0, -1, f).html.includes("font-weight:700"), false);
gleich("Escape bleibt sichtbar", zeileHtml("\\*kein\\* fett", { art: "absatz" }, 0, -1, f).html.includes("font-style:italic"), false);
gleich("Block: Liste eingerückt", blockStil(info[6], f).includes("margin-left:56px"), true);
gleich("Block: Bild reserviert Platz", blockStil(info[17], f).includes("margin-bottom:132px"), true);
gleich("Elemente", elemente("a **b *c*** [[X|Y]] [t](u) `k` #tag x#nein").map(e => e.art), ["fett", "wiki", "link", "code", "tag"]);
gleich("Wiki-Ziel", elemente("[[Plan|Mein]]")[0].ziel, "Plan");
gleich("unterstrich im Wort", elemente("snake_case_name").length, 0);
// Cursor schnappt aus dem versteckten Vorlauf
const t = "ab\n  - [ ] x";
const ti = analysiere(t), ta = anfaenge(t);
gleich("schnapp hinein", schnapp(t, ti, ta, 0, 4), 11);
gleich("schnapp Zeilenanfang", schnapp(t, ti, ta, 1, 3), 11);
gleich("schnapp nach links", schnapp(t, ti, ta, 11, 10), 2);
gleich("schnapp frei", schnapp(t, ti, ta, 11, 12), 12);
// Unterschied und Rückgängig
gleich("unterschied", unterschied("Hallo Welt", "Hallo schöne Welt"), { pos: 6, alt: "", neu: "schöne " });
{
    const be = (md, z, text, c) => {
        const r = blockEinsetzen(md, anfaenge(md), z, text, c);
        return [md.slice(0, r.von) + r.neu + md.slice(r.bis), r.a];
    };
    gleich("Block in leere Zeile nach Text", be("- a\n\n1. b", 1, "| x |"), ["- a\n\n| x |\n\n1. b", 10]);
    gleich("Block in leere Zeile zwischen Leerzeilen", be("a\n\n\n\nb", 2, "T"), ["a\n\nT\n\nb", 4]);
    gleich("Linie nach Text: nie Überschrift", be("Text", 0, "---\n", 4), ["Text\n\n---\n", 10]);
    gleich("Block am Ende", be("a\n", 1, "T"), ["a\n\nT", 4]);
    gleich("Block am Anfang einer leeren Notiz", be("", 0, "T", 0), ["T", 0]);
}
{
    const v = neuerVerlauf();
    merke(v, { pos: 1, alt: "/t", neu: "" }, 3, 1, 0, false);
    merke(v, { pos: 1, alt: "", neu: "| x |" }, 1, 2, 10, false);
    verbinde(v, 0, "a/tb", "a| x |b");
    gleich("verbinde: ein Schritt", v.schritte.length, 1);
    gleich("verbinde: zurück", zurueck(v), { von: 1, bis: 6, neu: "/t", cursor: 3 });
}
{
    const t = vorlage("besprechung", true, new Date(2026, 11, 25));
    gleich("Vorlage: Cursor hinter „Dabei:“", t.slice(0, ersteLuecke(t)).split("\n").pop(), "**Dabei:** ");
    const a = vorlage("aufgaben", false, new Date(2026, 11, 25));
    gleich("Vorlage: Cursor in erster Aufgabe", a.slice(0, ersteLuecke(a)).split("\n").pop(), "- [ ] ");
    gleich("ersteLuecke ohne Lücke", ersteLuecke("ab\ncd"), 5);
}
gleich("unterschied mit Hinweis", unterschied("x".repeat(200) + "ab", "x".repeat(200) + "aXb", 150), { pos: 201, alt: "", neu: "X" });
gleich("unterschied falscher Hinweis", unterschied("a" + "x".repeat(200), "b" + "x".repeat(200), 150), { pos: 0, alt: "a", neu: "b" });
gleich("zeileArt", [zeileArt("## x").art, zeileArt("- [x] y").an, zeileArt("text").art], ["titel", true, "absatz"]);
{
    const t2 = "a\n| x |\nb", i2 = analysiere(t2);
    const t3 = "a\n| x |\n|---|";
    gleich("aendereZeile Tabellenkopf", aendereZeile(i2, t3, anfaenge(t3), 2)[1].kopf, true);
    gleich("aendereZeile = analysiere", aendereZeile(i2, t3, anfaenge(t3), 2), analysiere(t3));
    const t4 = "```\nx\n```";
    gleich("aendereZeile im Code: alles neu", aendereZeile(analysiere(t4), t4, anfaenge(t4), 1), null);
    gleich("aendereZeile neuer Zaun: alles neu", aendereZeile(analysiere("a\nb"), "a\n```", anfaenge("a\n```"), 1), null);
}
gleich("unterschied gleiche Zeichen", unterschied("aaa", "aaaa"), { pos: 3, alt: "", neu: "a" });
const v = neuerVerlauf();
let zeit = 1000;
for (const [i, c] of [..."ab cd"].entries())
    merke(v, { pos: i, alt: "", neu: c }, i, i + 1, zeit += 100);
gleich("wortweise", v.schritte.map(s => s.neu), ["ab ", "cd"]);
const v2 = neuerVerlauf();
for (const [i, c] of [..." und mehr"].entries())
    merke(v2, { pos: 10 + i, alt: "", neu: c }, 0, 0, 1000 + i);
gleich("Leerzeichen vorn gehört zum Wort", v2.schritte.map(s => s.neu), [" und ", "mehr"]);
merke(v, { pos: 4, alt: "d", neu: "" }, 5, 4, zeit += 100);
merke(v, { pos: 3, alt: "c", neu: "" }, 4, 3, zeit += 100);
gleich("löschen zusammen", v.schritte.map(s => [s.pos, s.alt]), [[0, ""], [3, ""], [3, "cd"]]);
gleich("zurück", zurueck(v), { von: 3, bis: 3, neu: "cd", cursor: 5 });
gleich("wieder", wieder(v), { von: 3, bis: 5, neu: "", cursor: 3 });
merke(v, { pos: 3, alt: "", neu: "\n" }, 3, 4, zeit += 5000);
gleich("Zeilenumbruch eigener Schritt", v.schritte.length, 4);
// Befehle
gleich("fett an", umschalte("ein Wort", 4, 8, "**"), { von: 4, bis: 8, neu: "**Wort**", a: 6, b: 10 });
gleich("fett aus", umschalte("ein **Wort**", 6, 10, "**"), { von: 4, bis: 12, neu: "Wort", a: 4, b: 8 });
gleich("fett Leerzeichen draußen", umschalte("a Wort b", 1, 7, "**"), { von: 1, bis: 7, neu: " **Wort** ", a: 4, b: 8 });
gleich("kursiv am Wort", umschalte("ein Wort", 6, 6, "*"), { von: 4, bis: 8, neu: "*Wort*", a: 7, b: 7 });
gleich("kursiv nicht in fett", umschalte("**Wort**", 2, 6, "*").neu, "*Wort*");
gleich("leeres Paar", umschalte("a ", 2, 2, "~~"), { von: 2, bis: 2, neu: "~~~~", a: 4, b: 4 });
gleich("link", verlinke("geh hin", 4, 7), { von: 4, bis: 7, neu: "[hin]()", a: 10, b: 10 });
gleich("Art: Liste", setzeArt("a\nb", 0, 2, "punkt"), { von: 0, bis: 3, neu: "- a\n- b", a: 2, b: 6 });
gleich("Art: Liste aus", setzeArt("- a", 2, 2, "punkt").neu, "a");
gleich("Art: Nummer", setzeArt("a\n- b", 0, 4, "nummer").neu, "1. a\n2. b");
gleich("Art: Titel", setzeArt("- [x] Ziel", 8, 8, "titel2"), { von: 0, bis: 10, neu: "## Ziel", a: 5, b: 5 });
gleich("Art: Aufgabe behält Einzug", setzeArt("  - x", 4, 4, "aufgabe").neu, "  - [ ] x");
gleich("Codeblock", codeblock("x\ny", 0, 0).neu, "```\nx\n```");
gleich("einrücken", einruecken("a\n- b\n- c", 3, 8, false), { von: 2, bis: 9, neu: "  - b\n  - c", a: 5, b: 12 });
gleich("ausrücken", einruecken("  - b", 4, 4, true), { von: 0, bis: 5, neu: "- b", a: 2, b: 2 });
gleich("kein Einzug ohne Liste", einruecken("Text", 1, 1, false), null);
gleich("runter", verschiebe("a\nb\nc", 0, 0, true), { von: 0, bis: 3, neu: "b\na", a: 2, b: 2 });
gleich("hoch", verschiebe("a\nb\nc", 4, 4, false), { von: 2, bis: 5, neu: "c\nb", a: 2, b: 2 });
gleich("oben bleibt", verschiebe("a\nb", 0, 0, false), null);
gleich("mit Unterpunkten", verschiebe("- a\n  - a1\n- b", 0, 0, true).neu, "- b\n- a\n  - a1");
gleich("haken", haken("- [ ] x", 3), { von: 3, bis: 4, neu: "x" });
gleich("Tabelle ordnen", ordneTabelle("|a|bb|\n|:-|-:|\n|ccc|d|", analysiere("|a|bb|\n|:-|-:|\n|ccc|d|"), 2).neu, "| a   | bb  |\n| :-- | --: |\n| ccc | d   |");
gleich("Tabelle schon ordentlich", ordneTabelle("| a   |\n| --- |", analysiere("| a   |\n| --- |"), 0), null);
gleich("Gliederung", gliederung("# A\nx\n## **B** [[c|C]]\n```\n# nein\n```", analysiere("# A\nx\n## **B** [[c|C]]\n```\n# nein\n```")), [{ ebene: 1, text: "A", pos: 0 }, { ebene: 2, text: "B C", pos: 6 }]);
gleich("Fundstellen", fundstellen("Ab ab AB", "ab"), [0, 3, 6]);
gleich("Ersetzen", ersetzeAlle("Ab ab", "ab", "x"), { text: "x x", anzahl: 2 });
gleich("Wörter", woerter("# Titel\n- [ ] zwei Wörter | 3\n---"), 4);
gleich("Befehle filtern", filtere(befehle(), "ueber", true).map(b => b.id), ["titel1", "titel2", "titel3"]);
gleich("Befehle Umlaut", filtere(befehle(), "über", true).length, 3);
gleich("Vorlage", vorlage("tagebuch", true, new Date(2026, 11, 25)).split("\n")[0], "# Freitag, 25.12.2026");
gleich("Vorlage en", vorlage("besprechung", false, new Date(2026, 11, 25)).split("\n")[0], "# Meeting 2026-12-25");
const dk = deko(info);
gleich("Deko", dk.map(d => d.art), ["aufgabe", "aufgabe", "nummer", "zitat", "code", "tabelle", "linie", "bild"]);
gleich("Deko Code-Bereich", [dk[4].zeile, dk[4].bisZeile], [9, 12]);
gleich("Zwei Codeblöcke getrennt", deko(analysiere("```\na\n```\n```\nb\n```")).map(d => [d.zeile, d.bisZeile]), [[0, 2], [3, 5]]);
console.log(fehler.length ? fehler.join("\n") : "gut");
