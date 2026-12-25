.pragma library
function zz(n) {
    return (n < 10 ? "0" : "") + n;
}
// Stoppuhr/Timer: 1:02:03 oder 02:03, mit Hundertsteln auf Wunsch
function dauer(ms, hundertstel) {
    var s = Math.floor(ms / 1000), h = Math.floor(s / 3600), m = Math.floor(s / 60) % 60;
    var t = (h > 0 ? h + ":" + zz(m) : zz(m)) + ":" + zz(s % 60);
    return hundertstel ? t + "," + zz(Math.floor(ms / 10) % 100) : t;
}
// Uhrzeit in einer Zone aus dem Versatz in Minuten: {h, m, s, tag (Unterschied zu heute hier)}
function inZone(jetzt, versatz, hierVersatz) {
    var d = new Date(jetzt + versatz * 60000);
    var hier = new Date(jetzt + hierVersatz * 60000);
    var tag = Math.round((Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate()) - Date.UTC(hier.getUTCFullYear(), hier.getUTCMonth(), hier.getUTCDate())) / 86400000);
    return { h: d.getUTCHours(), m: d.getUTCMinutes(), s: d.getUTCSeconds(), tag: tag };
}
// Unterschied als Text: „+6 Std.“, „−5:30 Std.“, „Gleiche Zeit“
function unterschied(min, deutsch) {
    if (min === 0)
        return deutsch ? "Gleiche Zeit" : "Same time";
    var a = Math.abs(min), t = Math.floor(a / 60) + (a % 60 ? ":" + zz(a % 60) : "");
    return (min > 0 ? "+" : "−") + t + (deutsch ? " Std." : " h");
}
// Sonnenstand: Deklination und Länge, über der die Sonne gerade im Zenit steht (Grad)
function sonne(jetzt) {
    var d = new Date(jetzt);
    var start = Date.UTC(d.getUTCFullYear(), 0, 1);
    var tag = (jetzt - start) / 86400000;
    var dekl = -23.44 * Math.cos(2 * Math.PI * (tag + 10) / 365);
    var stunden = d.getUTCHours() + d.getUTCMinutes() / 60;
    return { dekl: dekl, laenge: -15 * (stunden - 12) };
}
// Höhe der Sonne als Kosinus des Zenitwinkels (> 0 = Tag)
function hell(breite, laenge, s) {
    var r = Math.PI / 180;
    return Math.sin(breite * r) * Math.sin(s.dekl * r) + Math.cos(breite * r) * Math.cos(s.dekl * r) * Math.cos((laenge - s.laenge) * r);
}
// Wochentage eines Weckers kurz beschreiben
function tageText(tage, deutsch) {
    if (!tage || tage.length === 0)
        return deutsch ? "Einmal" : "Once";
    var t = tage.slice().sort();
    if (t.length === 7)
        return deutsch ? "Jeden Tag" : "Every day";
    if (t.join() === "1,2,3,4,5")
        return deutsch ? "Werktags" : "Weekdays";
    if (t.join() === "0,6")
        return deutsch ? "Am Wochenende" : "Weekends";
    var namen = deutsch ? ["So", "Mo", "Di", "Mi", "Do", "Fr", "Sa"] : ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
    var reihe = [1, 2, 3, 4, 5, 6, 0].filter(function (x) { return t.indexOf(x) >= 0; });
    return reihe.map(function (x) { return namen[x]; }).join(", ");
}
// „in 7 Std. 12 Min.“
function bis(ms, deutsch) {
    var m = Math.max(1, Math.round(ms / 60000)), h = Math.floor(m / 60);
    m = m % 60;
    if (deutsch)
        return "in " + (h > 0 ? h + " Std. " : "") + (m > 0 || h === 0 ? m + " Min." : "");
    return "in " + (h > 0 ? h + " h " : "") + (m > 0 || h === 0 ? m + " min" : "");
}
