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
// --- Welle 7b: Aufklapp-Blöcke, Anhänge, Unterstreichen/Farbe, Blöcke, Kürzel ---
{
    const k = "Vorher\n<details>\n<summary>Mehr **dazu**</summary>\n\n- innen\n```\ncode\n```\n</details>\nDanach";
    const ki = analysiere(k);
    gleich("Aufklapp: Arten", ki.map(x => x.art), ["absatz", "klapp", "klappkopf", "leer", "punkt", "zaun", "code", "zaun", "klappende", "absatz"]);
    gleich("Aufklapp: zu versteckt Inhalt", ki.map(x => !!x.zu), [false, false, false, true, true, true, true, true, true, false]);
    gleich("Aufklapp: Kopf", [ki[2].marke, ki[2].ende, ki[2].offen, ki[2].klapp], [9, 22, false, undefined]);
    gleich("Aufklapp: Inhalt eingerückt", blockStil(ki[4], f).includes("margin-left:"), true);
    gleich("Aufklapp: zu ist winzig", blockStil(ki[4], f).includes("font-size:0.1pt"), true);
    for (const c of [-1, 0, 10, 20, 30, k.length])
        gleich("Aufklapp Rundreise " + c, rein(dokument(k, ki, c, f).replace(KOPF, "")), k);
    const ka = anfaenge(k);
    gleich("Aufklapp: Deko ohne zugeklappten Inhalt", deko(ki).map(d => d.art), ["klapp"]);
    gleich("Aufklapp: umschalten", klappUm(k, ki, ka, 2), { von: 7, bis: 16, neu: "<details open>" });
    const auf = k.replace("<details>", "<details open>"), ai = analysiere(auf);
    gleich("Aufklapp: offen zeigt Inhalt", ai.filter(x => x.zu).length, 0);
    gleich("Aufklapp: offen Deko", deko(ai).map(d => d.art), ["klapp", "punkt", "code"]);
    // Cursor: über den zugeklappten Inhalt springen
    const ende = ka[2] + ki[2].ende;
    gleich("schnapp: nach rechts aus dem Titel in die nächste sichtbare Zeile", schnapp(k, ki, ka, ende, ende + 1), ka[9]);
    gleich("schnapp: hoch aus „Danach“ ans Titelende", schnapp(k, ki, ka, ka[9], ka[8]), ende);
    gleich("schnapp: nicht in <summary>", schnapp(k, ki, ka, ka[2] + 9, ka[2] + 3), ka[2] + 9);
    gleich("Block: ganzer Aufklapp-Block", [blockUmfang(ki, 1), blockUmfang(ki, 2), blockUmfang(ki, 8)], [[1, 8], [1, 8], [1, 8]]);
    const w = klappWeg(k, ki, ka, 2);
    gleich("Aufklapp auflösen", k.slice(0, w.von) + w.neu + k.slice(w.bis), "Vorher\nMehr **dazu**\n\n- innen\n```\ncode\n```\nDanach");
    gleich("aendereZeile im Aufklapp: Flags bleiben", aendereZeile(ai, auf.replace("- innen", "- innen2"), anfaenge(auf.replace("- innen", "- innen2")), 4)[4], { art: "punkt", ebene: 0, marke: 2, klapp: 1 });
    gleich("aendereZeile auf summary: alles neu", aendereZeile(ai, auf, ka, 2), null);
    const neuK = aufklappText();
    gleich("neuer Aufklapp-Block", analysiere(neuK).map(x => x.art), ["klapp", "klappkopf", "leer", "klappende"]);
    gleich("neuer Aufklapp-Block: Cursor im Titel", neuK.slice(0, aufklappCursor()).endsWith("<summary>"), true);
    gleich("Aufklapp ohne Ende: kein Absturz", analysiere("<details>\n<summary>x</summary>\na").map(x => x.art), ["klapp", "klappkopf", "absatz"]);
}
{
    const d = "[Rechnung.pdf](Anh%C3%A4nge/Rechnung.pdf)";
    gleich("Datei-Zeile", zeileArt(d), { art: "datei", ziel: "Anh%C3%A4nge/Rechnung.pdf", marke: 1, ende: 13 });
    gleich("Netz-Link ist keine Datei", zeileArt("[Seite](https://a.de/x.pdf)").art, "absatz");
    gleich("Notiz-Link ist keine Datei", zeileArt("[Plan](Plan.md)").art, "absatz");
    gleich("Datei Rundreise", rein(dokument(d, analysiere(d), -1, f).replace(KOPF, "")), d);
    gleich("Datei Deko", deko(analysiere(d))[0].art, "datei");
}
{
    const u = "ein <u>Wort</u> und <span style=\"color:#e5484d\">rot</span> mit <mark style=\"background:#30a46c\">grün</mark>";
    gleich("HTML-Elemente", elemente(u).map(e => [e.art, e.farbe || ""]), [["unter", ""], ["farbe", "#e5484d"], ["mark", "#30a46c"]]);
    const h = zeileHtml(u, analysiere(u)[0], 0, 6, f);
    gleich("Tags bleiben am Cursor versteckt", [h.aktiv, h.html.includes("text-decoration:underline"), h.html.includes("color:#e5484d"), h.html.includes("background-color:#5530a46c")], ["", true, true, true]);
    gleich("HTML Rundreise", rein(dokument(u, analysiere(u), 6, f).replace(KOPF, "")), u);
    const ui = analysiere(u), ua = anfaenge(u);
    gleich("schnapp über <u> nach rechts", schnapp(u, ui, ua, 4, 5), 7);
    gleich("schnapp über </u> nach links", schnapp(u, ui, ua, 15, 14), 11);
    gleich("unterstreichen an", umschalteTag("ein Wort", 4, 8, "<u>", "</u>"), { von: 4, bis: 8, neu: "<u>Wort</u>", a: 7, b: 11 });
    gleich("unterstreichen aus", umschalteTag("ein <u>Wort</u>", 7, 11, "<u>", "</u>"), { von: 4, bis: 15, neu: "Wort", a: 4, b: 8 });
    gleich("unterstreichen am Wort", umschalteTag("ein Wort", 6, 6, "<u>", "</u>").neu, "<u>Wort</u>");
    gleich("färben", faerbe("ein Wort", 4, 8, "farbe", "#e5484d"), { von: 4, bis: 8, neu: "<span style=\"color:#e5484d\">Wort</span>", a: 32, b: 36 });
    const g = "<span style=\"color:#e5484d\">Wort</span>";
    gleich("Farbe tauschen", faerbe(g, 28, 32, "farbe", "#3e7bfa").neu, "<span style=\"color:#3e7bfa\">");
    gleich("Farbe weg", faerbe(g, 28, 32, "farbe", ""), { von: 0, bis: 39, neu: "Wort", a: 0, b: 4 });
    gleich("Marker", faerbe("x", 0, 1, "mark", "#d6a10b").neu, "<mark style=\"background:#d6a10b\">x</mark>");
    gleich("Farben in der Auswahl gehen auf", faerbe("a " + g + " b", 0, 45, "farbe", "#30a46c").neu, "<span style=\"color:#30a46c\">a Wort b</span>");
    gleich("Zeichen", zeichen("# Titel\n- [ ] **ab** <u>c</u>"), 9);
}
{
    const b = "# T\n- a\n  - a1\n- b\n\n```\nx\n```\n| a |\n| - |";
    const bi = analysiere(b);
    gleich("Blockumfang", [blockUmfang(bi, 1), blockUmfang(bi, 2), blockUmfang(bi, 6), blockUmfang(bi, 7), blockUmfang(bi, 8), blockUmfang(bi, 4)], [[1, 2], [2, 2], [5, 7], [5, 7], [8, 9], null]);
    const ziehe = (md, a, c, z) => {
        const r = verschiebeBlock(md, a, c, z);
        return r ? md.slice(0, r.von) + r.neu + md.slice(r.bis) : null;
    };
    gleich("Block nach unten ziehen", ziehe(b, 1, 2, 4), "# T\n- b\n- a\n  - a1\n\n```\nx\n```\n| a |\n| - |");
    gleich("Block nach oben ziehen", ziehe(b, 5, 7, 0), "```\nx\n```\n# T\n- a\n  - a1\n- b\n\n| a |\n| - |");
    gleich("Block ans Ende", ziehe("a\nb\nc", 0, 0, 3), "b\nc\na");
    gleich("Block auf sich selbst", verschiebeBlock(b, 1, 2, 2), null);
    const du = dupliziereBlock("a\nb", 0, 0);
    gleich("Block duplizieren", "a\nb".slice(0, du.von) + du.neu + "a\nb".slice(du.bis), "a\na\nb");
    const lo = (md, a, c) => {
        const r = loescheBlock(md, a, c);
        return md.slice(0, r.von) + r.neu + md.slice(r.bis);
    };
    gleich("Block löschen", [lo("a\nb\nc", 1, 1), lo("a\nb", 1, 1), lo("a", 0, 0)], ["a\nc", "a", ""]);
}
{
    gleich("Kürzel [] → Aufgabe", kurz("[] ", anfaenge("[] "), { pos: 2, alt: "", neu: " " }), { von: 0, bis: 3, neu: "- [ ] ", a: 6, b: 6 });
    gleich("Kürzel [ ] eingerückt", kurz("a\n  [ ] ", anfaenge("a\n  [ ] "), { pos: 7, alt: "", neu: " " }).neu, "  - [ ] ");
    gleich("Kürzel nur am Anfang", kurz("x [] ", anfaenge("x [] "), { pos: 4, alt: "", neu: " " }), null);
    const zt = "```js";
    gleich("Codezaun schließt sich", zaunZu(zt, analysiere(zt), anfaenge(zt), 0), { von: 5, bis: 5, neu: "\n\n```", a: 6, b: 6 });
    const zz = "```\nx\n```";
    gleich("Codezaun schon zu", zaunZu(zz, analysiere(zz), anfaenge(zz), 0), null);
}
{
    const t = "# Erste Sache\n## Größe & Form\ntext";
    const ti2 = analysiere(t);
    gleich("Inhaltsverzeichnis", inhaltsverzeichnis(t, ti2), "- [Erste Sache](#erste-sache)\n  - [Größe & Form](#größe--form)");
    gleich("Anker finden", [ankerStelle(t, ti2, "gr%C3%B6%C3%9Fe--form"), ankerStelle(t, ti2, "nichts")], [14, -1]);
    gleich("Befehl Aufklapp und Datei", ["aufklapp", "datei", "inhalt", "vorlage:projekt"].every(id => befehle().some(b => b.id === id)), true);
    gleich("Vorlage Projekt", vorlage("projekt", true, new Date(2026, 11, 25)).split("\n")[0], "# Projekt ");
}
{
    // Hinweis-Kasten: Kopfzeile + folgende Zitatzeilen gehören zusammen, Vorlauf versteckt
    const t = "Vorher\n> [!tip] Tipp\n> Inhalt\n> mehr\n\n> Zitat";
    const ci = analysiere(t);
    gleich("Callout Arten", ci.map(x => x.art), ["absatz", "callout", "callout", "callout", "leer", "zitat"]);
    gleich("Callout Typ und Rand", [ci[1].typ, ci[1].erste, ci[3].letzte, ci[1].marke], ["tip", true, true, 9]);
    gleich("Callout Deko", deko(ci).filter(d => d.art === "callout").map(d => [d.zeile, d.bisZeile, d.text]), [[1, 3, "tip"]]);
    gleich("Callout als Block", blockUmfang(ci, 2), [1, 3]);
    gleich("Callout Zeile braucht Zusammenhang", aendereZeile(ci, t, anfaenge(t), 2), null);
    // Datum-Chip: @TT.MM.JJJJ und @JJJJ-MM-TT, nicht mitten im Wort (Mail-Adresse)
    gleich("Datum-Chip", elemente("Fällig @28.12.2026 und @2027-01-05").filter(e => e.art === "datum").map(e => [e.von, e.bis]), [[7, 18], [23, 34]]);
    gleich("Kein Chip in Adresse", elemente("a@28.12.2026").filter(e => e.art === "datum").length, 0);
    gleich("Erwähnung Tage", datumsVorschlaege(new Date(2026, 11, 28), true).map(d => d.info).slice(0, 4), ["28.12.2026", "29.12.2026", "27.12.2026", "04.01.2027"]);
    gleich("Spalten", spaltenTabelle(3, true).split("\n")[0], "| Spalte 1 | Spalte 2 | Spalte 3 |");
    gleich("Spalten sind Tabelle", analysiere(spaltenTabelle(2, false)).map(x => x.art), ["tabelle", "trenn", "tabelle"]);
    // Menü: Gruppen, Beschreibung, Vorschau, neue Vorlagen in beiden Sprachen
    const b = befehle(true);
    gleich("Befehle mit Gruppe und Vorschau", b.every(x => x.gde && x.gen && x.ide && x.ien && x.bsp), true);
    gleich("Neue Befehle", ["callout:info", "spalten2", "spalten3", "erwaehnung", "vorlage:leseliste", "vorlage:wochenplan"].every(id => b.some(x => x.id === id)), true);
    gleich("Vorschau englisch", befehle(false).find(x => x.id === "punkt").bsp, "• Milk\n• Bread");
    gleich("Wochenplan ab Montag", vorlage("wochenplan", true, new Date(2026, 11, 31)).split("\n")[0], "# Woche ab 28.12.2026");
    gleich("Wochenplan Tage", (vorlage("wochenplan", false, new Date(2026, 11, 31)).match(/^## \w+ @/gm) || []).length, 7);
    gleich("Leseliste", analysiere(vorlage("leseliste", true, new Date())).some(x => x.art === "callout") && analysiere(vorlage("leseliste", true, new Date())).some(x => x.art === "tabelle"), true);
    gleich("Vorschau", vorschauHtml("# T\n> [!tip] Tipp\n- [ ] a\n<b>"), "<b><font size=\"5\">T</font></b><br><b>💡 Tipp</b><br>○ a<br>&lt;b&gt;");
    gleich("Vorlagen vollständig", vorlagen().every(v => vorlage(v.id, true, new Date()) !== "" && vorlage(v.id, false, new Date()) !== ""), true);
}
console.log(fehler.length ? fehler.join("\n") : "gut");
