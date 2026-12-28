// Läuft hinter orchard/apps/laden/katalog.js (siehe laden_test.sh). Meldet „gut" oder die erste Abweichung.
function los() {
    const felder = ["id", "name", "text", "kat", "unter", "quelle", "paket", "icon", "bild", "pop", "sterne", "stimmen", "neu", "groesse", "ampel", "grund", "merk", "fp", "ram", "worte"];
    const p = spalten(felder);
    if (p.name !== 1 || p.worte !== 19)
        return "spalten";
    const z = (name, paket, quelle, kat, unter, pop, sterne, stimmen, neu, merk, worte, bild) => [paket, name, name + " Beschreibung", kat, unter, quelle, paket, "", bild ?? "", pop, sterne, stimmen, neu, 0, 0, "Läuft gut", merk ?? "", "", 300, worte ?? ""];
    const zeilen = [
        z("GIMP", "gimp", "repo", "grafik", "malen", 70, 42, 300, 0, "aw", "photo paint", "/icons/gimp.png"),
        z("Krita", "krita", "repo", "grafik", "malen", 60, 46, 200, 0, "w"),
        z("Pinta", "pinta", "repo", "grafik", "", 30, 50, 2, 0, "pw"),
        z("Neuling", "com.example.Neu", "flatpak", "buero", "text", 10, 40, 6, 1798000000, "p", "", "https://dl.example/n.png"),
        z("Älter", "org.example.Alt", "flatpak", "buero", "text", 20, 0, 0, 1700000000, "")
    ];
    // Eintrag: Bilder unterscheiden, installiert aus der richtigen Menge
    const e = eintrag(zeilen[0], p, menge(["gimp"]), menge([]));
    if (!e.da || e.bilddatei !== "/icons/gimp.png" || e.bildurl !== "" || e.quelle !== "repo" || e.programm !== true)
        return "eintrag repo: " + JSON.stringify(e);
    const n = eintrag(zeilen[3], p, menge(["com.example.Neu"]), menge(["com.example.Neu"]));
    if (!n.da || n.bildurl !== "https://dl.example/n.png" || n.bilddatei !== "")
        return "eintrag flatpak";
    if (eintrag(zeilen[3], p, menge(["com.example.Neu"]), menge([])).da)
        return "Flatpak gilt nur über die Flatpak-Menge als installiert";
    // Suche: alle Wörter, Name vor Beschreibung, Stichworte zählen, Groß/klein egal
    const heu = heuhaufen(zeilen, p);
    if (suche(zeilen, heu, p, "krita", 10)[0][p.paket] !== "krita")
        return "suche genau";
    if (suche(zeilen, heu, p, "PHOTO", 10).map(x => x[p.paket]).join() !== "gimp")
        return "suche Stichwort";
    if (suche(zeilen, heu, p, "beschreibung", 10).length !== 5 || suche(zeilen, heu, p, "beschreibung", 2).length !== 2)
        return "suche Grenze";
    if (suche(zeilen, heu, p, "gimp krita", 10).length !== 0 || suche(zeilen, heu, p, "  ", 10).length !== 0)
        return "suche alle Wörter";
    if (suche(zeilen, heu, p, "in", 10)[0][p.paket] !== "pinta")
        return "suche: Namensanfang vor Beliebtheit: " + suche(zeilen, heu, p, "in", 10).map(x => x[p.paket]);
    // Sortieren: beliebt, top (Bayes, mind. 5 Stimmen), neu (nur mit Datum), name, passt
    if (sortiere(zeilen, p, "beliebt").map(x => x[p.paket]).join() !== "gimp,krita,pinta,org.example.Alt,com.example.Neu")
        return "beliebt";
    if (sortiere(zeilen, p, "top").map(x => x[p.paket]).join() !== "krita,gimp,com.example.Neu")
        return "top: " + sortiere(zeilen, p, "top").map(x => x[p.paket]);
    if (sortiere(zeilen, p, "neu").map(x => x[p.paket]).join() !== "com.example.Neu,org.example.Alt")
        return "neu";
    if (sortiere(zeilen, p, "name")[0][p.paket] !== "org.example.Alt")
        return "name (Ä vorn): " + sortiere(zeilen, p, "name").map(x => x[p.name]);
    if (sortiere(zeilen, p, "passt").map(x => x[p.paket]).join() !== "pinta,com.example.Neu")
        return "passt";
    if (zeilen[0][p.paket] !== "gimp")
        return "sortiere ändert die Liste";
    if (bayes(50, 1) >= bayes(46, 200))
        return "bayes: eine 5 schlägt nicht 200 Stimmen";
    // Filtern nach Kategorie und Unterkategorie, „-“ = ohne
    if (filtere(zeilen, p, "grafik", "").length !== 3 || filtere(zeilen, p, "grafik", "malen").length !== 2 || filtere(zeilen, p, "grafik", "-").map(x => x[p.paket]).join() !== "pinta" || filtere(zeilen, p, "", "").length !== 5)
        return "filtere";
    const gemischt = [z("A", "a", "repo", "", "", 1, 0, 0, 0, ""), z("B", "b", "repo", "", "", 1, 0, 0, 0, "")];
    gemischt[1][p.ampel] = 1;
    if (nurGruen(gemischt, p, true).length !== 1 || nurGruen(gemischt, p, false).length !== 2)
        return "nurGruen";
    if (groesseText(9000000, true) !== "9,0 MB" || groesseText(1234567890, false) !== "1.2 GB" || groesseText(0, true) !== "" || groesseText(45000000, true) !== "45 MB")
        return "groesseText";
    if (!istBereich({ kat: "treiber" }) || istBereich({ kat: "spiele" }) || istBereich(null))
        return "istBereich";
    if (bereichSymbol("treiber", "ton", [{ id: "ton", symbol: "volume_up" }]) !== "volume_up" || bereichSymbol("themes", "zeiger") !== "arrow_selector_tool" || bereichSymbol("schriften", "code") !== "font_download")
        return "bereichSymbol";
    if (ampelFarbe(0) !== "gut" || ampelFarbe(1) !== "vorsicht" || ampelFarbe(2) !== "warnung")
        return "ampelFarbe";
    if (sterneText(43, true) !== "4,3" || sterneText(43, false) !== "4.3" || sterneText(50, true) !== "5,0")
        return "sterneText";
    return "gut";
}
console.log(los());
