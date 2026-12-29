.pragma library
// Kurze Zeitangaben für Listen und Köpfe. sek: Unix-Sekunden, de: Deutsch?, jetzt: Date (für Tests).

function kurz(sek, de, jetzt) {
    const d = new Date(sek * 1000);
    const n = jetzt ?? new Date();
    const tag = x => new Date(x.getFullYear(), x.getMonth(), x.getDate()).getTime();
    const abstand = Math.round((tag(n) - tag(d)) / 86400000);
    const zwei = x => (x < 10 ? "0" : "") + x;
    if (abstand === 0)
        return zwei(d.getHours()) + ":" + zwei(d.getMinutes());
    if (abstand === 1)
        return de ? "Gestern" : "Yesterday";
    if (abstand > 1 && abstand < 7)
        return (de ? ["Sonntag", "Montag", "Dienstag", "Mittwoch", "Donnerstag", "Freitag", "Samstag"] : ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"])[d.getDay()];
    return de ? zwei(d.getDate()) + "." + zwei(d.getMonth() + 1) + "." + String(d.getFullYear()).slice(2) : d.getFullYear() + "-" + zwei(d.getMonth() + 1) + "-" + zwei(d.getDate());
}

// Überschrift der Gruppe in der Liste: Heute, Gestern, Diese Woche, Letzte Woche, dann Monate (ältere Jahre mit Jahr).
function gruppe(sek, de, jetzt) {
    const d = new Date(sek * 1000);
    const n = jetzt ?? new Date();
    const tag = x => new Date(x.getFullYear(), x.getMonth(), x.getDate()).getTime();
    const abstand = Math.round((tag(n) - tag(d)) / 86400000);
    if (abstand <= 0)
        return de ? "Heute" : "Today";
    if (abstand === 1)
        return de ? "Gestern" : "Yesterday";
    // Woche ab Montag
    const wochentag = (n.getDay() + 6) % 7;
    if (abstand <= wochentag)
        return de ? "Diese Woche" : "This Week";
    if (abstand <= wochentag + 7)
        return de ? "Letzte Woche" : "Last Week";
    const monate = de ? ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"] : ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
    return monate[d.getMonth()] + (d.getFullYear() !== n.getFullYear() ? " " + d.getFullYear() : "");
}

function lang(sek, de) {
    const d = new Date(sek * 1000);
    const zwei = x => (x < 10 ? "0" : "") + x;
    const monate = de ? ["Januar", "Februar", "März", "April", "Mai", "Juni", "Juli", "August", "September", "Oktober", "November", "Dezember"] : ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
    const uhr = zwei(d.getHours()) + ":" + zwei(d.getMinutes());
    return de ? d.getDate() + ". " + monate[d.getMonth()] + " " + d.getFullYear() + " um " + uhr : monate[d.getMonth()] + " " + d.getDate() + ", " + d.getFullYear() + " at " + uhr;
}

// Initialen für den runden Absenderkreis.
function initialen(name, adresse) {
    const s = String(name || adresse || "?").replace(/["']/g, "").trim();
    const teile = s.split(/[\s.@_-]+/).filter(x => x.length > 0);
    if (teile.length >= 2 && name)
        return (teile[0][0] + teile[teile.length - 1][0]).toUpperCase();
    return (teile[0] || "?").slice(0, 1).toUpperCase();
}

// Ruhige, gut unterscheidbare Farbe aus der Adresse.
function farbe(adresse) {
    const f = ["#5b8def", "#e5484d", "#22a06b", "#e8793a", "#8b5cf6", "#0f9d8a", "#e0557b", "#c2803a", "#3b82f6", "#6b7280"];
    let h = 0;
    for (const z of String(adresse || "").toLowerCase())
        h = (h * 31 + z.charCodeAt(0)) >>> 0;
    return f[h % f.length];
}

function groesse(b, de) {
    if (b < 1024)
        return b + " B";
    if (b < 1024 * 1024)
        return Math.round(b / 1024) + " KB";
    return (b / 1048576).toFixed(1).replace(".", de ? "," : ".") + " MB";
}
