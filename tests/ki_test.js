// Läuft hinter dem Inhalt von markdown.js (siehe ki_test.sh). Meldet „gut" oder die erste Abweichung.
const S = { akzent: "#123456", mono: "Mono", grund: "#222222" };
const teile = b => b.punkte ? b.punkte.map(p => p.html) : b.kopf ? b.kopf.concat(...b.reihen) : [b.html || ""];
const html = t => JSON.stringify(bloecke(t, S).map(b => b.punkte || b.kopf ? teile(b) : b.html));
const ERLAUBT = /^<\/?(b|i|s|br|a|span|a href="[A-Za-z0-9\-_.!~*()%]+" style="color:#123456"|span style="font-family:'Mono';background-color:#222222")>$/;
const boese = [
    "<img src='http://example.com/x.png'>", "<script>x</script>", "![x](http://example.com/a.png)", "![x](file:///etc/passwd)", "[x](javascript:alert(1))", "[x](file:///etc/passwd)",
    "[x](http://example.com/\"><img src=x>)", "**<b onclick=x>**", "`<img src=x>`", "| <img src=x> | b |\n|---|---|\n| [a](http://example.com/'x) | <i> |", "- <img src=x>\n  <a href=x>", "> <table>", "# <h1 style=x>",
    "&lt;img src=x&gt;", "[<img src=x>](http://example.com)", "http://example.com/<img>", "*".repeat(5000), "`".repeat(3000) + "a", "[".repeat(3000), "\\<img src=x>", "<http://example.com/a>"];
function los() {
    for (const t of boese)
        for (const b of bloecke(t, S))
            for (const h of teile(b))
                for (const tag of h.match(/<[^>]*>?/g) || [])
                    if (!ERLAUBT.test(tag))
                        return "fremdes Tag " + tag + " aus " + t.slice(0, 60);
    const gleich = [
        ["a **b** *c* ~~d~~", '["a <b>b</b> <i>c</i> <s>d</s>"]'],
        ["snake_case_name und 2 * 3 * 4", '["snake_case_name und 2 * 3 * 4"]'],
        ["1 < 2 & 3", '["1 &lt; 2 &amp; 3"]'],
        ["[x](javascript:alert(1))", '["x (javascript:alert(1))"]'],
        ["- a\n- [x] b", '[["a","b"]]'],
        ["eins\nzwei\n\ndrei", '["eins<br>zwei","drei"]'],
        ["| a | **b** |\n|---|---|\n| 1 |\n| x | y | z |", '[["a","<b>b</b>","1","","x","y"]]']];
    for (const [t, soll] of gleich)
        if (html(t) !== soll)
            return t + " → " + html(t);
    const c = bloecke("Text\n```sh\necho <b> **x**\n\n# kein Titel\n```\nEnde", S);
    if (c.length !== 3 || c[1].art !== "code" || c[1].sprache !== "sh" || c[1].text !== "echo <b> **x**\n\n# kein Titel")
        return "Code " + JSON.stringify(c);
    if (bloecke("```\noffen", S)[0].text !== "offen")
        return "offener Code";
    if (lesbar(encodeURIComponent("https://ex\u0430mple.com/ä")) !== "https://ex%D0%B0mple.com/%C3%A4" || lesbar("file%3A%2F%2F%2Fx") !== "" || lesbar(encodeURIComponent("https://example.com/a%20b")) !== "https://example.com/a%20b")
        return "lesbar";
    return "gut";
}
console.log(los());
