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

// Kurz für Kacheln: „1 Std. 32 Min.“ / „47 Min.“ / „1 Min. 30 s“ / „52 s“
// Unter 10 Minuten mit Sekunden – „2 Min.“ für 1:30 wäre zu grob.
function lang(ms, deutsch) {
    const s = Math.round((ms || 0) / 1000);
    if (s < 60)
        return s + " s";
    const min = deutsch ? " Min." : " min";
    if (s < 600)
        return Math.floor(s / 60) + min + (s % 60 > 0 ? " " + s % 60 + " s" : "");
    let h = Math.floor(s / 3600), m = Math.round(s % 3600 / 60);
    if (m === 60) {
        h += 1;
        m = 0;
    }
    if (h === 0)
        return m + min;
    return h + (deutsch ? " Std." : " h") + (m > 0 ? " " + m + min : "");
}

// Das Kapitel zur Zeit t in [[beginn_ms, titel], …] (sortiert): Index oder -1
function kapitelBei(kapitel, t) {
    if (!kapitel || kapitel.length === 0)
        return -1;
    let lo = 0, hi = kapitel.length - 1, i = -1;
    while (lo <= hi) {
        const mitte = (lo + hi) >> 1;
        if (kapitel[mitte][0] <= t) {
            i = mitte;
            lo = mitte + 1;
        } else
            hi = mitte - 1;
    }
    return i;
}

// Sprungziel für Bild↑/Bild↓: Beginn des nächsten bzw. vorigen Kapitels (wie im Spieler üblich: steht man
// mehr als 3 s im Kapitel, geht „zurück“ erst an dessen Anfang). -1, wenn es keins gibt.
function kapitelZiel(kapitel, t, richtung) {
    const i = kapitelBei(kapitel, t);
    if (richtung > 0)
        return i + 1 < (kapitel ? kapitel.length : 0) ? kapitel[i + 1][0] : -1;
    if (i < 0)
        return -1;
    if (t - kapitel[i][0] > 3000)
        return kapitel[i][0];
    return i > 0 ? kapitel[i - 1][0] : 0;
}

// Welche der n Kacheln im Zeitleisten-Bild zur Zeit t gehört (Kachel k zeigt k·dauer/n)
function kachelBei(t, dauer, n) {
    if (!(dauer > 0) || !(n > 0))
        return 0;
    return Math.max(0, Math.min(n - 1, Math.floor(t / dauer * n)));
}

// Ein Bild weiter/zurück bei Pause: Abstand aus der Bildrate (ohne Angabe 25 Bilder je Sekunde)
function bildDauer(fps) {
    return fps > 1 && fps < 1000 ? 1000 / fps : 40;
}

// Wo es weitergeht: nur, wenn man schon etwas gesehen hat und nicht fast fertig ist.
// „Fast fertig“ = im Abspann: die letzte Minute bzw. 5 %, aber nie mehr als ein Zehntel (kurze Videos).
function fortsetzen(pos, gesamt) {
    if (!(pos > 30000) || !(gesamt > 0))
        return 0;
    if (pos > gesamt - Math.min(Math.max(60000, gesamt * 0.05), gesamt * 0.1))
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

// Gesehen: zu Ende geschaut oder bis in den Abspann (wo fortsetzen() nicht mehr greift)
function gesehen(g) {
    if (!g)
        return false;
    return !!g.fertig || (g.dauer > 0 && g.pos > 30000 && fortsetzen(g.pos, g.dauer) === 0);
}

// Die Reihe „Weiterschauen“: angefangene Videos (zuletzt geschaute zuerst) und – wenn mitNaechster – die
// nächste Folge nach einer fertig geschauten, sofern sie noch nicht angefangen ist. Höchstens max Einträge.
// gesehen: {schluessel: {pos, dauer, zeit, titel, fertig, seite?}}, alle: sortierte Videos, ix: {pfad: index}.
// Einträge sind die Videos selbst; die nächste Folge trägt naechste: true (als Kopie).
function weiterschauen(gesehenListe, alle, ix, mitNaechster, max) {
    const l = [];
    const drin = {};
    for (const k in gesehenListe) {
        const g = gesehenListe[k];
        if (fortsetzen(g.pos, g.dauer) > 0) {
            const e = ix[k] !== undefined ? alle[ix[k]] : g.seite ? { p: k, n: g.titel, o: "", d: g.dauer, v: "", seite: g.seite } : null;
            if (e) {
                l.push({ e: e, zeit: g.zeit });
                drin[k] = true;
            }
        } else if (mitNaechster && gesehen(g) && ix[k] !== undefined) {
            const n = naechstes(alle, k);
            if (n && !gesehenListe[n.p])
                l.push({ e: Object.assign({}, n, { naechste: true }), zeit: g.zeit });
        }
    }
    l.sort((a, b) => b.zeit - a.zeit);
    const aus = [];
    for (const x of l) {
        if (x.e.naechste && (drin[x.e.p] || aus.some(y => y.p === x.e.p)))
            continue;
        aus.push(x.e);
        if (aus.length >= (max || 20))
            break;
    }
    return aus;
}

// Ordner mit Anzahl, Vorschaubild und wie viele schon gesehen sind: [{ordner, n, anzahl, gesehen, v, d}]
function ordnerMitStand(alle, gesehenListe, wurzelName) {
    const m = {};
    for (const e of alle) {
        const k = e.o;
        if (!m[k])
            m[k] = { ordner: k, n: k === "" ? wurzelName : k, anzahl: 0, gesehen: 0, v: "", d: 0 };
        m[k].anzahl += 1;
        if (gesehen(gesehenListe[e.p]))
            m[k].gesehen += 1;
        if (m[k].v === "" && e.v)
            m[k].v = e.v;
    }
    return Object.keys(m).sort(vergleiche).map(k => m[k]);
}
