.pragma library
// Zeiten und Größen für die Video-App. Ohne QML-Abhängigkeiten, damit tests/video_test.sh es prüfen kann.

// 75000 → „1:15“, 3725000 → „1:02:05“
function dauer(ms) {
    if (!(ms > 0))
        return "0:00";
    const s = Math.floor(ms / 1000);
    const h = Math.floor(s / 3600), m = Math.floor(s % 3600 / 60), r = s % 60;
    const zwei = n => (n < 10 ? "0" : "") + n;
    return h > 0 ? h + ":" + zwei(m) + ":" + zwei(r) : m + ":" + zwei(r);
}

// Kurz für Kacheln: „1 Std. 32 Min.“ / „47 Min.“ / „52 s“
function lang(ms, deutsch) {
    const s = Math.round((ms || 0) / 1000);
    if (s < 60)
        return s + " s";
    const h = Math.floor(s / 3600), m = Math.round(s % 3600 / 60);
    if (h === 0)
        return m + (deutsch ? " Min." : " min");
    return h + (deutsch ? " Std. " : " h ") + m + (deutsch ? " Min." : " min");
}

// Wo es weitergeht: nur, wenn man schon etwas gesehen hat und nicht fast fertig ist.
function fortsetzen(pos, gesamt) {
    if (!(pos > 30000) || !(gesamt > 0))
        return 0;
    if (pos > gesamt - Math.max(60000, gesamt * 0.05))
        return 0;
    return pos;
}

// Anteil 0…1 für den Fortschrittsbalken unter einer Kachel
function anteil(pos, gesamt) {
    return gesamt > 0 ? Math.max(0, Math.min(1, pos / gesamt)) : 0;
}

// Untertitel zur Zeit t (ms) in sortierten [[von, bis, text], …]; mehrere gleichzeitig untereinander.
// Binäre Suche nach dem letzten Beginn ≤ t, dann rückwärts alle, die noch laufen.
function untertitelBei(cues, t) {
    if (!cues || cues.length === 0)
        return "";
    let lo = 0, hi = cues.length - 1, letzte = -1;
    while (lo <= hi) {
        const mitte = (lo + hi) >> 1;
        if (cues[mitte][0] <= t) {
            letzte = mitte;
            lo = mitte + 1;
        } else
            hi = mitte - 1;
    }
    const an = [];
    for (let i = letzte; i >= 0 && i > letzte - 8; i--)
        if (cues[i][1] > t)
            an.unshift(cues[i][2]);
    return an.join("<br>");
}

// Natürlich sortiert: „Folge 2“ vor „Folge 10“
function vergleiche(a, b) {
    return String(a).localeCompare(String(b), undefined, { numeric: true, sensitivity: "base" });
}

// Das nächste Video im selben Ordner (für „Nächstes Video“), sonst null.
function naechstes(alle, pfad) {
    const i = alle.findIndex(e => e.p === pfad);
    if (i < 0 || i + 1 >= alle.length)
        return null;
    return alle[i + 1].o === alle[i].o ? alle[i + 1] : null;
}
