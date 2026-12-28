.pragma library
// Rechnen mit Tagen und Terminen für die Kalender-App. Ohne QML, damit tests/kalender_zeit_test.js es prüfen kann.
// Zeiten kommen als „2026-12-24T14:00“ (Ortszeit) oder „2026-12-24“ (ganztägig, Ende ausschließlich).

function zz(n) {
    return (n < 10 ? "0" : "") + n;
}
function tagText(d) {
    return d.getFullYear() + "-" + zz(d.getMonth() + 1) + "-" + zz(d.getDate());
}
function zeitText(d) {
    return tagText(d) + "T" + zz(d.getHours()) + ":" + zz(d.getMinutes());
}
function lies(s) {
    const m = /^(\d{4})-(\d{2})-(\d{2})(?:T(\d{2}):(\d{2}))?/.exec(s || "");
    if (!m)
        return new Date(NaN);
    return new Date(+m[1], +m[2] - 1, +m[3], +(m[4] || 0), +(m[5] || 0));
}
function tag(d) {
    return new Date(d.getFullYear(), d.getMonth(), d.getDate());
}
function plusTage(d, n) {
    return new Date(d.getFullYear(), d.getMonth(), d.getDate() + n, d.getHours(), d.getMinutes());
}
function plusMonate(d, n) {
    const z = new Date(d.getFullYear(), d.getMonth() + n, 1);
    const letzter = new Date(z.getFullYear(), z.getMonth() + 1, 0).getDate();
    return new Date(z.getFullYear(), z.getMonth(), Math.min(d.getDate(), letzter));
}
function gleicherTag(a, b) {
    return a.getFullYear() === b.getFullYear() && a.getMonth() === b.getMonth() && a.getDate() === b.getDate();
}
// Erster Tag der Woche, die d enthält (beginn: 1 = Montag, 0 = Sonntag).
function wochenStart(d, beginn) {
    return plusTage(tag(d), -((d.getDay() - beginn + 7) % 7));
}
// ISO-Kalenderwoche
function kw(d) {
    const t = new Date(Date.UTC(d.getFullYear(), d.getMonth(), d.getDate()));
    const wt = t.getUTCDay() || 7;
    t.setUTCDate(t.getUTCDate() + 4 - wt);
    const j = new Date(Date.UTC(t.getUTCFullYear(), 0, 1));
    return Math.ceil(((t - j) / 86400000 + 1) / 7);
}
// Sichtbarer Bereich je Ansicht → [von, bis) als Date (liste: ab dem Tag d so viele Tage wie listeTage)
function bereich(ansicht, d, beginn, listeTage) {
    if (ansicht === "liste")
        return [tag(d), plusTage(tag(d), listeTage || 30)];
    if (ansicht === "tag")
        return [tag(d), plusTage(tag(d), 1)];
    if (ansicht === "woche") {
        const s = wochenStart(d, beginn);
        return [s, plusTage(s, 7)];
    }
    if (ansicht === "monat") {
        const s = wochenStart(new Date(d.getFullYear(), d.getMonth(), 1), beginn);
        return [s, plusTage(s, 42)];
    }
    return [new Date(d.getFullYear(), 0, 1), new Date(d.getFullYear() + 1, 0, 1)];
}
function schritt(ansicht, d, n, listeTage) {
    if (ansicht === "liste")
        return plusTage(d, n * (listeTage || 30));
    if (ansicht === "tag")
        return plusTage(d, n);
    if (ansicht === "woche")
        return plusTage(d, 7 * n);
    if (ansicht === "monat")
        return plusMonate(d, n);
    return new Date(d.getFullYear() + n, d.getMonth(), 1);
}
// Minuten seit Mitternacht des Tages t (kann < 0 oder > 1440 sein bei Terminen über Mitternacht)
function minutenAm(s, t) {
    return Math.round((lies(s) - tag(t)) / 60000);
}
// Termine eines Tages (mit Uhrzeit) in Spalten legen, wenn sie sich überschneiden.
// → [{ t, oben, unten (Minuten, auf den Tag begrenzt), spalte, spalten }]
function lege(termine, t) {
    const l = [];
    for (const x of termine) {
        if (x.ganztag || mehrtaegig(x))
            continue;
        const o = Math.max(0, minutenAm(x.beginn, t));
        let u = Math.min(1440, minutenAm(x.ende, t));
        if (u <= 0 && !(o === 0 && minutenAm(x.beginn, t) === 0) || o >= 1440)
            continue;
        u = Math.max(u, o + 20); // kurze Termine bleiben greifbar
        l.push({ t: x, oben: o, unten: u, spalte: 0, spalten: 1 });
    }
    l.sort((a, b) => a.oben - b.oben || b.unten - a.unten);
    // Gruppen von sich überschneidenden Terminen; in jeder Gruppe die erste freie Spalte.
    let gruppe = [], ende = -1;
    const fertig = g => {
        const n = Math.max(1, ...g.map(x => x.spalte + 1));
        for (const x of g)
            x.spalten = n;
    };
    for (const x of l) {
        if (x.oben >= ende && gruppe.length > 0) {
            fertig(gruppe);
            gruppe = [];
        }
        const belegt = gruppe.filter(y => y.unten > x.oben).map(y => y.spalte);
        let s = 0;
        while (belegt.indexOf(s) >= 0)
            s++;
        x.spalte = s;
        gruppe.push(x);
        ende = Math.max(ende, x.unten);
    }
    if (gruppe.length > 0)
        fertig(gruppe);
    return l;
}
// Termine, die am Tag t liegen (ganztägig oder mit Zeit)
function amTag(termine, t) {
    const a = tag(t), b = plusTage(a, 1);
    return termine.filter(x => {
        const s = lies(x.beginn), e = lies(x.ende);
        if (x.ganztag)
            return s < b && e > a;
        return s < b && (e > a || (+e === +s && s >= a));
    });
}
// Termin mit Uhrzeit, der einen ganzen Tag oder länger dauert: steht oben bei den ganztägigen
function mehrtaegig(x) {
    const s = lies(x.beginn), e = lies(x.ende);
    return !x.ganztag && (e - s) >= 86400000 * 0.99 && !gleicherTag(s, new Date(+e - 60000));
}
// Ganztägige und mehrtägige Termine einer Woche in Reihen legen: → [{ t, von, bis (Spalten 0..tage-1), reihe }]
function balken(termine, start, tage) {
    const ende = plusTage(start, tage);
    const l = [];
    for (const x of termine) {
        const s = lies(x.beginn), e = lies(x.ende);
        if (!x.ganztag && !mehrtaegig(x))
            continue;
        if (!(s < ende && e > start))
            continue;
        const von = Math.max(0, Math.round((tag(s) - start) / 86400000));
        const letzt = x.ganztag ? plusTage(tag(e), -1) : tag(new Date(+e - 60000));
        const bis = Math.min(tage - 1, Math.round((letzt - start) / 86400000));
        l.push({ t: x, von: von, bis: Math.max(von, bis), reihe: 0 });
    }
    l.sort((a, b) => a.von - b.von || (b.bis - b.von) - (a.bis - a.von));
    const reihen = [];
    for (const x of l) {
        let r = 0;
        while ((reihen[r] || []).some(y => !(y.bis < x.von || y.von > x.bis)))
            r++;
        (reihen[r] = reihen[r] || []).push(x);
        x.reihe = r;
    }
    return l;
}
// Auf ein Raster runden (Minuten)
function runde(m, raster) {
    return Math.round(m / raster) * raster;
}
// „14:00 – 15:30“
function spanne(x) {
    if (x.ganztag)
        return "";
    const s = lies(x.beginn), e = lies(x.ende);
    return zz(s.getHours()) + ":" + zz(s.getMinutes()) + " – " + zz(e.getHours()) + ":" + zz(e.getMinutes());
}
// Bereich, der für eine Ansicht geladen wird: der sichtbare plus ein Puffer, damit Blättern sofort geht.
function puffer(ansicht, von, bis) {
    const p = ansicht === "tag" ? 7 : ansicht === "woche" ? 14 : ansicht === "monat" ? 35 : ansicht === "liste" ? 7 : 0;
    return [plusTage(von, -p), plusTage(bis, p)];
}
// Liste: Tage mit Terminen im Bereich [von, bis) → [{ tag, termine }], mehrtägige an jedem ihrer Tage
function nachTagen(termine, von, bis) {
    const l = [];
    for (let d = tag(von); d < bis; d = plusTage(d, 1)) {
        const t = amTag(termine, d).sort((a, b) => (b.ganztag - a.ganztag) || a.beginn.localeCompare(b.beginn));
        if (t.length > 0)
            l.push({ tag: d, termine: t });
    }
    return l;
}
// Freie Zeit am Tag t zwischen von und bis (Minuten) ohne Termine mit Uhrzeit; nur Lücken ab mindestens
// min Minuten → [[anfang, ende], …] in Minuten seit Mitternacht
function frei(termine, t, von, bis, min) {
    const belegt = amTag(termine, t).filter(x => !x.ganztag && !mehrtaegig(x))
        .map(x => [Math.max(von, minutenAm(x.beginn, t)), Math.min(bis, minutenAm(x.ende, t))])
        .filter(x => x[1] > x[0]).sort((a, b) => a[0] - b[0]);
    const l = [];
    let ab = von;
    for (const b of belegt) {
        if (b[0] - ab >= min)
            l.push([ab, b[0]]);
        ab = Math.max(ab, b[1]);
    }
    if (bis - ab >= min)
        l.push([ab, bis]);
    return l;
}
// Schnelleingabe: „Morgen 15 Uhr Zahnarzt @Praxis“, „Fr 9-10:30 Team“, „24.12. ganztägig Heiligabend“,
// „tomorrow 3pm lunch for 90 min“ → { titel, beginn, ende, ganztag, ort, erkannt }. dauer: Vorgabe in Minuten,
// standardTag: Tag ohne Datumsangabe (sonst heute).
// Erkennt Tage (heute, morgen, übermorgen, Wochentage, „nächsten Freitag“, 24.12.(2026), „am 24.“, „in 3 Tagen“),
// Uhrzeiten (15 Uhr, 15:30, um 9, 3pm, 14-16 Uhr, von 14 bis 16), Dauer (für 2 Stunden, 30 min), ganztägig und @Ort.
function deute(text, jetzt, dauer, standardTag) {
    const G = "(?=[\\s,.!?;]|$)";
    let r = " " + String(text || "").replace(/\s+/g, " ") + " ";
    const heute = tag(jetzt || new Date());
    let t = null, ab = -1, bis = -1, lang = -1, ganz = false, ort = "", tageszeit = -1;
    function suche(muster) {
        return new RegExp(muster, "i").exec(r);
    }
    function weg(m) {
        r = r.slice(0, m.index) + " " + r.slice(m.index + m[0].length);
    }
    function nimm(muster) {
        const m = suche(muster);
        if (m)
            weg(m);
        return m;
    }
    function stunde(h, mi, zusatz) {
        h = +h;
        mi = +(mi || 0);
        const z = (zusatz || "").toLowerCase();
        if (z === "pm" && h < 12)
            h += 12;
        if (z === "am" && h === 12)
            h = 0;
        return h <= 24 && mi < 60 ? Math.min(1440, h * 60 + mi) : -1;
    }
    let m = nimm("\\s@\\s*([^@]+?)\\s*$");
    if (m)
        ort = m[1].trim();
    if (nimm("\\s(ganztägig|ganztags|den ganzen tag|all[- ]day)" + G))
        ganz = true;
    // Tage
    if (nimm("\\s(übermorgen|day after tomorrow)" + G))
        t = plusTage(heute, 2);
    else if (nimm("\\s(morgen|tomorrow)" + G))
        t = plusTage(heute, 1);
    else if (nimm("\\s(heute|today|tonight)" + G))
        t = heute;
    if (t === null && (m = nimm("\\s(?:in|nach)\\s+(\\d{1,3})\\s+(tagen|tag|days?|wochen|woche|weeks?)" + G)))
        t = plusTage(heute, +m[1] * (/^w/i.test(m[2]) ? 7 : 1));
    if (t === null) {
        const wt = { sonntag: 0, montag: 1, dienstag: 2, mittwoch: 3, donnerstag: 4, freitag: 5, samstag: 6, sonnabend: 6, sunday: 0, monday: 1, tuesday: 2, wednesday: 3, thursday: 4, friday: 5, saturday: 6, "so.": 0, "mo.": 1, "di.": 2, "mi.": 3, "do.": 4, "fr.": 5, "sa.": 6, mo: 1, di: 2, mi: 3, fr: 5, sa: 6, sun: 0, mon: 1, tue: 2, wed: 3, thu: 4, fri: 5, sat: 6 };
        m = nimm("\\s(?:(?:am|on)\\s+)?(?:(nächsten|nächster|nächste|kommenden|kommender|next)\\s+)?(sonntag|montag|dienstag|mittwoch|donnerstag|freitag|samstag|sonnabend|sunday|monday|tuesday|wednesday|thursday|friday|saturday|so\\.|mo\\.|di\\.|mi\\.|do\\.|fr\\.|sa\\.|mo|di|mi|fr|sa|mon|tue|wed|thu|fri|sat|sun)" + G);
        if (m) {
            let n = (wt[m[2].toLowerCase()] - heute.getDay() + 7) % 7;
            if (m[1] && n === 0)
                n = 7;
            t = plusTage(heute, n);
        }
    }
    if (t === null && (m = suche("\\s(?:(?:am|on)\\s+)?(\\d{1,2})\\.(\\d{1,2})\\.(\\d{2,4})?" + G))) {
        const j = m[3] ? (m[3].length === 2 ? 2000 + +m[3] : +m[3]) : heute.getFullYear();
        let d = new Date(j, +m[2] - 1, +m[1]);
        if (d.getMonth() === +m[2] - 1 && d.getDate() === +m[1]) {
            if (!m[3] && d < heute)
                d = new Date(j + 1, +m[2] - 1, +m[1]);
            t = d;
            weg(m);
        }
    }
    if (t === null && (m = suche("\\s(\\d{4})-(\\d{2})-(\\d{2})" + G))) {
        t = new Date(+m[1], +m[2] - 1, +m[3]);
        weg(m);
    }
    if (t === null && (m = suche("\\s(?:am|on)\\s+(\\d{1,2})\\.?" + G))) {
        let d = new Date(heute.getFullYear(), heute.getMonth(), +m[1]);
        if (d.getDate() === +m[1]) {
            if (d < heute)
                d = plusMonate(d, 1);
            t = d;
            weg(m);
        }
    }
    // („so“ und „do“ nur mit Punkt – als Wörter zu häufig.) Uhrzeiten: erst Spannen, dann einzelne
    const Z1 = "(\\d{1,2})(?:[:.](\\d{2}))?";
    if ((m = suche("\\s(?:von|from|um|at|ab)?\\s*" + Z1 + "\\s*(am|pm|uhr|h)?\\s*(?:-|–|bis|to|until)\\s*" + Z1 + "\\s*(am|pm|uhr|h)?" + G))) {
        const z2 = (m[6] || "").toLowerCase(), z1 = (m[3] || "").toLowerCase();
        const a = stunde(m[1], m[2], z1 === "uhr" || z1 === "h" || z1 === "" ? (z2 === "pm" && +m[1] < 12 && +m[1] <= +m[4] ? "pm" : "") : z1);
        const b = stunde(m[4], m[5], z2 === "uhr" || z2 === "h" ? "" : z2);
        if (a >= 0 && b >= 0 && (m[2] || m[5] || z1 || z2 || /von|from|um|at|bis|to|until/i.test(m[0]))) {
            ab = a;
            bis = b > a ? b : b + 1440;
            weg(m);
        }
    }
    if (ab < 0 && (m = suche("\\s(?:um|at|ab|gegen)\\s+" + Z1 + "\\s*(am|pm|uhr|h)?" + G) || suche("\\s" + Z1 + "\\s*(am|pm|uhr)" + G) || suche("\\s(\\d{1,2})[:](\\d{2})()" + G))) {
        const a = stunde(m[1], m[2], m[3] === "uhr" || m[3] === "h" ? "" : m[3]);
        if (a >= 0) {
            ab = a;
            weg(m);
        }
    }
    if ((m = nimm("\\s(?:für|for)?\\s*(\\d+(?:[,.]\\d+)?)\\s*(stunden|stunde|std\\.?|hours?|hrs?|h|minuten|min\\.?|minutes?|mins?)" + G)))
        lang = Math.round(parseFloat(m[1].replace(",", ".")) * (/^(st|h)/i.test(m[2]) ? 60 : 1));
    if (ab < 0) {
        const tz = [["(früh|morgens|in the morning)", 8 * 60], ["(mittags|noon|zu mittag)", 12 * 60], ["(nachmittags|afternoon)", 15 * 60], ["(abends|am abend|heute abend|evening|tonight)", 19 * 60]];
        for (const x of tz)
            if (nimm("\\s" + x[0] + G)) {
                tageszeit = x[1];
                break;
            }
        if (tageszeit >= 0)
            ab = tageszeit;
    }
    const titel = r.replace(/\s+/g, " ").trim().replace(/^(am|um|at|on|von|from|,|-|–)\s+/i, "").replace(/\s+(am|um|at|on|von|from|,|-|–)$/i, "").trim();
    const erkannt = t !== null || ab >= 0 || ganz;
    const d = t ?? (standardTag ? tag(standardTag) : heute);
    if (ab >= 0 && !ganz) {
        const s = new Date(d.getFullYear(), d.getMonth(), d.getDate(), 0, ab);
        const e = new Date(d.getFullYear(), d.getMonth(), d.getDate(), 0, bis >= 0 ? bis : ab + (lang > 0 ? lang : (dauer || 60)));
        return { titel: titel, beginn: zeitText(s), ende: zeitText(e), ganztag: false, ort: ort, erkannt: true };
    }
    if (erkannt)
        return { titel: titel, beginn: tagText(d), ende: tagText(plusTage(d, 1)), ganztag: true, ort: ort, erkannt: true };
    return { titel: titel, beginn: "", ende: "", ganztag: false, ort: ort, erkannt: false };
}
