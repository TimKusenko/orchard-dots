.pragma library
// Rechnungen für den Tagesplan (ohne Oberfläche, in tests/alltag_plan_test.js geprüft).

// „2026-12-27T09:30:00“ → Minuten seit Mitternacht des Tages `tag` (Termine über Mitternacht werden abgeschnitten).
function minuten(iso, tag) {
    if (!iso || iso.length < 16)
        return 0;
    if (iso.slice(0, 10) < tag)
        return 0;
    if (iso.slice(0, 10) > tag)
        return 24 * 60;
    return Number(iso.slice(11, 13)) * 60 + Number(iso.slice(14, 16));
}

function uhr(m) {
    m = Math.max(0, Math.min(24 * 60, Math.round(m)));
    return String(Math.floor(m / 60)).padStart(2, "0") + ":" + String(m % 60).padStart(2, "0");
}

// „9“, „9:30“, „0930“, „9.30“ → Minuten; unlesbar → -1.
function lies(text) {
    const t = String(text).trim().replace(".", ":");
    let m = /^(\d{1,2})(?::(\d{2}))?$/.exec(t) || /^(\d{2})(\d{2})$/.exec(t);
    if (!m)
        return -1;
    const h = Number(m[1]), mi = Number(m[2] || 0);
    if (h > 24 || mi > 59 || (h === 24 && mi > 0))
        return -1;
    return h * 60 + mi;
}

// Zeitlich überlappende Einträge nebeneinander: jedem { von, bis } eine Spalte und die Spaltenzahl seiner Gruppe.
function spalten(eintraege) {
    const l = eintraege.map((e, i) => ({ i: i, von: e.von, bis: Math.max(e.bis, e.von + 15) })).sort((a, b) => a.von - b.von || b.bis - a.bis);
    const aus = new Array(eintraege.length);
    let gruppe = [], ende = -1, enden = [];
    function schliessen() {
        const n = enden.length;
        for (const g of gruppe)
            aus[g.i].anzahl = n;
        gruppe = [];
        enden = [];
    }
    for (const e of l) {
        if (e.von >= ende && gruppe.length > 0)
            schliessen();
        let s = enden.findIndex(x => x <= e.von);
        if (s < 0) {
            s = enden.length;
            enden.push(e.bis);
        } else
            enden[s] = e.bis;
        aus[e.i] = { spalte: s, anzahl: 1 };
        gruppe.push(e);
        ende = Math.max(ende, e.bis);
    }
    schliessen();
    return aus;
}

// Nächste freie Lücke von `dauer` Minuten ab `ab` (auf 15 Minuten aufgerundet), zwischen `frueh` und 24 Uhr; sonst -1.
function frei(belegt, ab, dauer, frueh) {
    let start = Math.max(frueh || 0, Math.ceil(ab / 15) * 15);
    const l = belegt.map(b => [b.von, Math.max(b.bis, b.von + 1)]).sort((a, b) => a[0] - b[0]);
    for (let runde = 0; runde < 200; runde++) {
        const stoss = l.find(b => b[0] < start + dauer && b[1] > start);
        if (!stoss)
            return start + dauer <= 24 * 60 ? start : -1;
        start = Math.ceil(stoss[1] / 15) * 15;
    }
    return -1;
}
