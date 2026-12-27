// Läuft mit node hinter orchard/apps/notizen/Schreiben.js (siehe notizen_test.sh).
const fehler = [];
function gleich(name, ist, soll) {
    if (JSON.stringify(ist) !== JSON.stringify(soll))
        fehler.push(name + ": " + JSON.stringify(ist) + " statt " + JSON.stringify(soll));
}
// Titel aus der ersten Zeile
gleich("titel", titelAus("\n\n# Einkauf für **Samstag**\nMilch"), "Einkauf für Samstag");
gleich("titel ohne Kopfdaten", titelAus("---\ntags: [a]\n---\n- [ ] Ruf: Oma an?"), "Ruf Oma an");
gleich("titel leer", titelAus("  \n"), "");
gleich("titel lang", titelAus("Wort ".repeat(30)).length <= 80, true);
gleich("autoName", [autoName("Neue Notiz"), autoName("Neue Notiz 12"), autoName("New note 2"), autoName("Neue Notizen")], [true, true, true, false]);
gleich("verweis", [verweisBei("a [[Plan|P]] b", 4), verweisBei("x [Netz](https://a.b) y", 5), verweisBei("geh https://c.d/e. jetzt", 8), verweisBei("nichts", 2)], ["notiz:Plan", "https://a.b", "https://c.d/e.", ""]);
gleich("vorschau", [vorschau("# Einkauf\n\n- [ ] **Milch**\n", "Einkauf"), vorschau("Ideen\nmehr [[Schlaf|schlafen]]", "Ideen"), vorschau("Plan für heute", "Plan")], ["Milch", "mehr schlafen", "Plan für heute"]);
gleich("vorschau ohne HTML", vorschau("Text <u>unter</u> und <span style=\"color:#e5484d\">rot</span>\n<details>\n<summary>Mehr</summary>", "x"), "Text unter und rot Mehr");
gleich("titel ohne HTML", titelAus("<u>Plan</u> B"), "Plan B");
gleich("markiere", markiere("Milch <b> & Brot, milch", "milch", "#f00"), "<b><font color=\"#f00\">Milch</font></b> &lt;b&gt; &amp; Brot, <b><font color=\"#f00\">milch</font></b>");
gleich("markiere zwei Wörter", markiere("Plan B", "b plan", "#0"), "<b><font color=\"#0\">Plan</font></b> <b><font color=\"#0\">B</font></b>");
gleich("markiere ohne Frage", markiere("a<b", "", "#0"), "a&lt;b");
gleich("vorschau ohne leere Punkte", vorschau("# Tag\n\n## Gut\n- \n- [ ] \nText", "Tag"), "Text");
console.log(fehler.length ? fehler.join("\n") : "gut");
