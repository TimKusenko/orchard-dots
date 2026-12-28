.pragma library
// Stößt ein Fenster an den Rand, an dem die Leiste steht? Dann blendet sie sich aus (leiste.ausblenden = automatisch).
// Ohne Qt, damit tests/fenster_test.sh es prüfen kann.
//   fenster: Hyprlands Fensterangaben (hyprctl clients -j): at, size, floating, fullscreen, hidden, mapped, workspace.id
//   bildschirm: { x, y, width, height, arbeitsflaeche, besondere, besondereName } – sichtbare Arbeitsfläche(n),
//               am einfachsten über bildschirm(hyprctl-Eintrag) unten
//   rand: "oben" oder "unten"; reserve: so tief reicht die Leiste in den Bildschirm (Höhe + Abstand)
// Gekachelte und maximierte Fenster zählen immer, schwebende nur, wenn sie in den Bereich der Leiste ragen.
function belegt(fenster, bildschirm, rand, reserve) {
    if (!bildschirm || !fenster || typeof fenster.length !== "number")
        return false;
    const sichtbar = [bildschirm.arbeitsflaeche, bildschirm.besondere].filter(id => typeof id === "number" && id !== 0);
    // Hyprland 0.57 nennt die offene besondere Fläche am Bildschirm nur beim Namen (ohne id).
    const besondere = typeof bildschirm.besondereName === "string" ? bildschirm.besondereName : "";
    for (let i = 0; i < fenster.length; i++) {
        const f = fenster[i];
        if (!f || f.mapped === false || f.hidden === true || !f.workspace)
            continue;
        if (sichtbar.indexOf(f.workspace.id) < 0 && (besondere === "" || f.workspace.name !== besondere))
            continue;
        const at = paar(f.at);
        const size = paar(f.size);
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

// [x, y] aus Hyprlands Angaben. Quickshell reicht Listen als QVariantList durch: für die ist Array.isArray()
// falsch, obwohl Länge und Einträge stimmen – deshalb nur nach Länge und Zahlen fragen.
function paar(v) {
    if (!v || typeof v !== "object" || !(v.length >= 2))
        return [0, 0];
    const a = Number(v[0]), b = Number(v[1]);
    return [isFinite(a) ? a : 0, isFinite(b) ? b : 0];
}

// Ein Eintrag aus „hyprctl -j monitors“ → { x, y, width, height, arbeitsflaeche, besondere, besondereName } in
// logischen Punkten (Skalierung und Drehung herausgerechnet). Ohne brauchbare Größe: null.
function bildschirm(j) {
    if (!j || typeof j.width !== "number" || typeof j.height !== "number" || j.width <= 0 || j.height <= 0)
        return null;
    const s = typeof j.scale === "number" && j.scale > 0 ? j.scale : 1;
    const quer = (j.transform ?? 0) % 2 === 1;
    const sw = j.specialWorkspace ?? {};
    return {
        x: typeof j.x === "number" ? j.x : 0,
        y: typeof j.y === "number" ? j.y : 0,
        width: (quer ? j.height : j.width) / s,
        height: (quer ? j.width : j.height) / s,
        arbeitsflaeche: j.activeWorkspace?.id ?? 0,
        besondere: typeof sw.id === "number" ? sw.id : 0,
        besondereName: typeof sw.name === "string" ? sw.name : ""
    };
}

// leiste.ausblenden → was gilt: "automatisch", "nie" oder "immer"; Unbekanntes heißt automatisch.
function modus(ausblenden) {
    return ["automatisch", "nie", "immer"].indexOf(ausblenden) < 0 ? "automatisch" : ausblenden;
}

// Steht auf der sichtbaren Arbeitsfläche dieses Bildschirms ein Fenster im Vollbild? (Leiste und Ränder treten dann
// zurück.) bildschirm wie aus bildschirm() oben; fenster wie bei belegt(). Quickshell 0.3 meldet hasFullscreen unter
// Hyprland 0.57 nicht mehr – deshalb aus den Fensterangaben gerechnet.
function vollbild(fenster, bildschirm) {
    if (!bildschirm || !fenster || typeof fenster.length !== "number")
        return false;
    for (let i = 0; i < fenster.length; i++) {
        const f = fenster[i];
        if (!f || f.mapped === false || f.hidden === true || !f.workspace)
            continue;
        if (f.workspace.id === bildschirm.arbeitsflaeche && bildschirm.arbeitsflaeche !== 0 && Number(f.fullscreen ?? 0) >= 2)
            return true;
    }
    return false;
}

// Name des Bildschirms mit dem Fokus aus „hyprctl -j monitors“ (Name → Eintrag); ohne Angabe "".
function fokus(monitore) {
    if (!monitore || typeof monitore !== "object")
        return "";
    for (const n in monitore)
        if (monitore[n] && monitore[n].focused === true)
            return n;
    return "";
}
