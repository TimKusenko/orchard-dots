.pragma library
// Stößt ein Fenster an den Rand, an dem die Leiste steht? Dann blendet sie sich aus (leiste.ausblenden = automatisch).
// Ohne Qt, damit tests/fenster_test.sh es prüfen kann.
//   fenster: Hyprlands Fensterangaben (hyprctl clients -j): at, size, floating, fullscreen, hidden, mapped, workspace.id
//   bildschirm: { x, y, width, height, arbeitsflaeche, besondere } – sichtbare Arbeitsfläche(n) des Bildschirms
//   rand: "oben" oder "unten"; reserve: so tief reicht die Leiste in den Bildschirm (Höhe + Abstand)
// Gekachelte und maximierte Fenster zählen immer, schwebende nur, wenn sie in den Bereich der Leiste ragen.
function belegt(fenster, bildschirm, rand, reserve) {
    if (!bildschirm || !Array.isArray(fenster))
        return false;
    const sichtbar = [bildschirm.arbeitsflaeche, bildschirm.besondere].filter(id => typeof id === "number" && id !== 0);
    for (const f of fenster) {
        if (!f || f.mapped === false || f.hidden === true || !f.workspace || sichtbar.indexOf(f.workspace.id) < 0)
            continue;
        const at = Array.isArray(f.at) ? f.at : [0, 0];
        const size = Array.isArray(f.size) ? f.size : [0, 0];
        // Liegt es überhaupt auf diesem Bildschirm (wichtig bei schwebenden, die hinüberragen)?
        if (at[0] + size[0] <= bildschirm.x || at[0] >= bildschirm.x + bildschirm.width)
            continue;
        if (!f.floating || (f.fullscreen ?? 0) > 0)
            return true;
        if (rand === "unten" ? at[1] + size[1] > bildschirm.y + bildschirm.height - reserve : at[1] < bildschirm.y + reserve)
            return true;
    }
    return false;
}

// leiste.ausblenden → was gilt: "automatisch", "nie" oder "immer"; Unbekanntes heißt automatisch.
function modus(ausblenden) {
    return ["automatisch", "nie", "immer"].indexOf(ausblenden) < 0 ? "automatisch" : ausblenden;
}
