.pragma library
// Rechnungen für Gesundheit und Training (ohne Oberfläche, in tests/alltag_gesundheit_test.js geprüft).

// Tage [{datum, schritte, …}] → Säulen [{wert, text}]; mehr als 120 Tage werden zu Wochen (Mittel der Tage mit Messung).
function saeulen(tage, art, beschrifte) {
    if (tage.length <= 120)
        return tage.map(t => ({ wert: t[art] ?? null, text: beschrifte(t.datum, false) }));
    const aus = [];
    for (let i = tage.length % 7; i < tage.length; i += 7) {
        const w = tage.slice(i, i + 7).map(t => t[art]).filter(x => x !== undefined && x !== null);
        aus.push({ wert: w.length ? w.reduce((a, b) => a + b, 0) / w.length : null, text: beschrifte(tage[i].datum, true) });
    }
    return aus;
}

// Mittel über die Tage mit Messung; null, wenn keine.
function mittel(tage, art) {
    const w = tage.map(t => t[art]).filter(x => x !== undefined && x !== null);
    return w.length ? w.reduce((a, b) => a + b, 0) / w.length : null;
}

// An wie vielen Tagen mit Messung das Ziel erreicht wurde → {erreicht, gemessen}
function zielTage(tage, art, ziel) {
    const w = tage.map(t => t[art]).filter(x => x !== undefined && x !== null);
    return { erreicht: w.filter(x => x >= ziel).length, gemessen: w.length };
}

// Tage in Folge (bis gestern oder heute), an denen das Ziel erreicht wurde.
function serie(tage, art, ziel) {
    let n = 0;
    for (let i = tage.length - 1; i >= 0; i--) {
        const w = tage[i][art];
        if (w !== undefined && w !== null && w >= ziel)
            n++;
        else if (i === tage.length - 1)
            continue; // heute ist noch nicht vorbei
        else
            break;
    }
    return n;
}

// Gewichte [{datum, wert}] im Bereich von..bis → Punkte {x 0…1, wert, datum}
function punkte(liste, von, bis) {
    const a = Date.parse(von), b = Date.parse(bis);
    const span = Math.max(1, b - a);
    return liste.filter(p => p.datum >= von && p.datum <= bis).map(p => ({ x: (Date.parse(p.datum) - a) / span, wert: p.wert, datum: p.datum }));
}

// Minuten → „7 h 05“ / „45 min“
function dauer(min) {
    min = Math.round(min);
    if (min < 60)
        return min + " min";
    return Math.floor(min / 60) + " h " + String(min % 60).padStart(2, "0");
}

// Laufen/Gehen: Minuten je km als „5:12 /km“; sonst „“
function tempo(sekunden, meter) {
    if (!meter || meter < 200 || !sekunden)
        return "";
    const s = Math.round(sekunden / (meter / 1000));
    return Math.floor(s / 60) + ":" + String(s % 60).padStart(2, "0") + " /km";
}

// Montag der Woche eines ISO-Datums (als ISO)
function wochenbeginn(iso) {
    const d = new Date(Date.UTC(Number(iso.slice(0, 4)), Number(iso.slice(5, 7)) - 1, Number(iso.slice(8, 10))));
    d.setUTCDate(d.getUTCDate() - (d.getUTCDay() + 6) % 7);
    return d.toISOString().slice(0, 10);
}

// Trainings → Minuten je Woche für die letzten n Wochen bis `heute` → [{woche, minuten}]
function wochen(trainings, heute, n) {
    const ende = wochenbeginn(heute);
    const aus = [];
    for (let i = n - 1; i >= 0; i--) {
        const d = new Date(Date.parse(ende) - i * 7 * 86400000);
        aus.push({ woche: d.toISOString().slice(0, 10), minuten: 0 });
    }
    const index = {};
    aus.forEach((w, i) => index[w.woche] = i);
    for (const t of trainings) {
        const i = index[wochenbeginn(t.beginn.slice(0, 10))];
        if (i !== undefined)
            aus[i].minuten += Math.round(t.dauer / 60);
    }
    return aus;
}

const ARTEN = {
    laufen: ["directions_run", "Laufen", "Running"],
    gehen: ["directions_walk", "Gehen", "Walking"],
    rad: ["directions_bike", "Radfahren", "Cycling"],
    schwimmen: ["pool", "Schwimmen", "Swimming"],
    wandern: ["hiking", "Wandern", "Hiking"],
    kraft: ["fitness_center", "Krafttraining", "Strength"],
    yoga: ["self_improvement", "Yoga", "Yoga"],
    hiit: ["bolt", "Intervalltraining", "Intervals"],
    crosstrainer: ["elliptical", "Crosstrainer", "Elliptical"],
    rudern: ["rowing", "Rudern", "Rowing"],
    tanzen: ["music_note", "Tanzen", "Dance"],
    ski: ["downhill_skiing", "Skifahren", "Skiing"],
    fussball: ["sports_soccer", "Fußball", "Football"],
    training: ["exercise", "Training", "Workout"]
};
function art(a) {
    return ARTEN[a] ?? ARTEN.training;
}
