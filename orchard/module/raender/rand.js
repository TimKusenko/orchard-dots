.pragma library
// Rechnungen für die Fühler am Bildschirmrand. Ohne Qt, damit tests/schnellzugriff_test.sh sie prüfen kann.

// Dicke des Fühlers in px. wunsch: Einstellung (2–8). amOberenRand: Streifen oben oder Ecke.
// luft: so viel Platz ist zwischen Bildschirmrand und Leiste (-1: oben ist keine Leiste).
// Liegt oben eine Leiste, bleibt der Fühler über ihr, statt ihre Knöpfe zu verdecken.
function dicke(wunsch, amOberenRand, luft) {
    const w = Math.max(2, Math.min(8, Math.round(Number(wunsch) || 5)));
    if (!amOberenRand || luft < 0)
        return w;
    return luft >= 3 ? Math.min(w, luft - 1) : 2;
}

// Was beim Ablauf der Verzögerung passiert. drin: Maus im Fühler. nachsicht: sie ist erst eben kurz
// hinausgerutscht. Ergebnis: "auf" (öffnen), "warten" (beim Zurückkommen öffnen) oder "nichts".
function entscheide(drin, nachsicht) {
    return drin ? "auf" : nachsicht ? "warten" : "nichts";
}
