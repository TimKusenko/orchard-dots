pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine

// Verbindung zu orchard-infra: Geräteliste, Zustand, Meldungen.
Singleton {
    id: wurzel

    readonly property bool an: Einstellungen.wert("infrastruktur.an", false) === true
    property var arten: []
    property var werte: ({}) // Name → [Reihenfolge, deutsch, englisch, Einheit]
    property var eingerichtet: [] // aus geraete.json
    property var zustand: ({}) // id → letzter Zustand
    property var verlauf: ({}) // id → [[zeit, wert|null, 1|0 erreichbar], …]
    property var ereignisse: ({}) // id → [[zeit, art, de, en], …], älteste zuerst
    property real zeit: 0
    property string meldung: ""
    property bool meldungGut: true
    property Item rueckfrage: null
    readonly property bool prueft: pruefer.laeuft
    readonly property var geraete: eingerichtet.map(g => Object.assign({}, zustand[g.id] ?? {}, g))
    readonly property var nachId: {
        const o = {};
        for (const g of geraete)
            o[g.id] = g;
        return o;
    }
    readonly property bool bereit: arten.length > 0
    property var _schlange: []
    property var _jetzt: null
    property var _antwort: []

    // Aus anderen Seiten (z. B. Fernzugriff): ein Gerät anlegen oder zeigen. Das Fenster wechselt dafür zu „Geräte".
    signal neuesGeraet(string art, var vorlage)
    signal zeigeGeraet(string id)

    function melde(text, gut) {
        meldung = text;
        meldungGut = gut === true;
    }
    // Kurze Aufrufe, einer nach dem anderen: Ein neuer bricht nie einen ab, der gerade speichert.
    // dann(ok, zeilen, meldung); ohne dann erscheint ein Fehler als Meldung.
    function tue(arg, eingabe, dann) {
        _schlange = _schlange.concat([{ arg: arg, eingabe: eingabe, dann: dann }]);
        _weiter();
    }
    function _weiter() {
        if (_jetzt !== null || _schlange.length === 0)
            return;
        _jetzt = _schlange[0];
        _schlange = _schlange.slice(1);
        _antwort = [];
        ruf.rufe(["orchard-infra"].concat(_jetzt.arg), _jetzt.eingabe ? JSON.stringify(_jetzt.eingabe) : "");
    }
    function lade() {
        if (arten.length === 0)
            tue(["arten"], null, (ok, l) => {
                const w = {};
                l[l.length - 1].werte.forEach((x, i) => w[x[0]] = [i, x[1], x[2], x[3]]);
                werte = w;
                arten = l.slice(0, -1);
            });
        tue(["liste"], null, (ok, l, m) => {
            if (ok)
                eingerichtet = l;
            else
                melde(m);
        });
    }
    function pruefe(id) {
        pruefer.rufe(["orchard-infra", "pruefe"].concat(id ? ["--nur", id] : []));
    }
    // Dienste an die Schalter angleichen. Werte mitgeben, weil das Speichern der Einstellungen etwas später passiert.
    function gleicheAb(an, waechter, minuten) {
        tue(["abgleich", an ? "1" : "0", waechter ? "1" : "0", String(minuten)]);
    }
    function schalte(neu) {
        Einstellungen.setze("infrastruktur.an", neu);
        gleicheAb(neu, Einstellungen.wert("infrastruktur.waechter", true), Einstellungen.wert("infrastruktur.minuten", 5));
    }
    function art(id) {
        return arten.find(a => a.id === id) ?? { symbol: "dns", de: "", en: "", felder: [], kurve: "" };
    }
    function dauer(s) {
        const t = Math.floor(s / 86400), h = Math.floor(s % 86400 / 3600), m = Math.floor(s % 3600 / 60);
        return t > 0 ? t + Sprache.t(" T ", " d ") + h + Sprache.t(" Std.", " h") : h > 0 ? h + Sprache.t(" Std. ", " h ") + m + " min" : m + " min";
    }
    function vor(z) {
        const s = Date.now() / 1000 - z;
        return z <= 0 ? Sprache.t("noch nie", "never") : s < 60 ? Sprache.t("gerade eben", "just now") : Sprache.t("vor ", "") + dauer(s) + Sprache.t("", " ago");
    }
    function zeige(name, w) {
        const e = werte[name]?.[3] ?? "";
        if (typeof w === "boolean")
            return w ? Sprache.t("Ja", "Yes") : Sprache.t("Nein", "No");
        if (typeof w !== "number")
            return String(w);
        if (e === "s")
            return dauer(w);
        if (e === "d")
            return w + Sprache.t(w === 1 ? " Tag" : " Tage", w === 1 ? " day" : " days");
        if (e === "ms" && w < 1)
            return "< 1 ms";
        return w.toLocaleString(Sprache.gebiet, "f", Number.isInteger(w) || name === "status" ? 0 : w < 10 ? 2 : 1) + (e ? " " + e : "");
    }
    // [[Bezeichnung, Text, Name], …] in fester Reihenfolge; „3 von 5" statt zweier Zeilen.
    function zeilen(g) {
        const w = g.werte ?? {}, l = [];
        for (const n of Object.keys(w).filter(n => werte[n] !== undefined).sort((a, b) => werte[a][0] - werte[b][0])) {
            if (n.endsWith("_an") && w[n.slice(0, -3)] !== undefined)
                continue;
            const t = w[n + "_an"] !== undefined ? w[n + "_an"] + Sprache.t(" von ", " of ") + w[n] + Sprache.t(" an", " on") : zeige(n, w[n]);
            l.push([Sprache.t(werte[n][1], werte[n][2]), t, n]);
        }
        return l;
    }
    // Lage eines Geräts: pause, neu (noch nie geprüft), weg (antwortet nicht), warnung, gut.
    function lage(g) {
        if (!g || g.pause)
            return g ? "pause" : "neu";
        if (g.bereit === undefined)
            return "neu";
        if (g.bereit === false)
            return "weg";
        return (g.warnungen ?? []).length > 0 ? "warnung" : "gut";
    }
    function lageFarbe(l) {
        return l === "gut" ? Optik.gut : l === "weg" ? Optik.warnung : l === "warnung" ? Optik.vorsicht : Optik.leise;
    }
    function lageText(l) {
        return l === "gut" ? Sprache.t("In Ordnung", "Up") : l === "weg" ? Sprache.t("Ausgefallen", "Down") : l === "warnung" ? Sprache.t("Warnung", "Warning") : l === "pause" ? Sprache.t("Pausiert", "Paused") : Sprache.t("Ungeprüft", "Not checked");
    }
    // Punkte der letzten `stunden`.
    function punkte(id, stunden) {
        const ab = Date.now() / 1000 - stunden * 3600;
        return (verlauf[id] ?? []).filter(p => p[0] >= ab);
    }
    function erreichbar(p) {
        return p.length > 2 ? p[2] === 1 : p[1] !== null && p[1] !== undefined;
    }
    // Verfügbarkeit in Prozent oder -1, wenn es noch keine Messung gibt.
    function verfuegbar(id, stunden) {
        const l = punkte(id, stunden);
        return l.length === 0 ? -1 : l.filter(p => erreichbar(p)).length / l.length * 100;
    }
    function prozent(v) {
        return v < 0 ? "–" : (v >= 99.95 ? "100" : v.toLocaleString(Sprache.gebiet, "f", v >= 99 ? 2 : 1)) + " %";
    }
    // Hauptwert der Art (Antwort, Auslastung, Leistung …): [Bezeichnung, Text] oder null.
    function haupt(g) {
        const k = art(g.art).kurve, w = g.werte?.[k];
        return w === undefined || w === null ? null : [Sprache.t(werte[k]?.[1] ?? "", werte[k]?.[2] ?? ""), zeige(k, w)];
    }
    function adresse(g) {
        return g.host || g.url || "";
    }
    function text(w) {
        return typeof w === "string" ? w : Sprache.t(w.de ?? "", w.en ?? "");
    }

    Ruf {
        id: ruf
        onZeile: o => wurzel._antwort.push(o)
        onFertig: (code, m) => {
            const j = wurzel._jetzt, l = wurzel._antwort;
            wurzel._jetzt = null;
            if (j.dann)
                j.dann(code === 0, l, m || (code === 0 ? "" : Sprache.t("Der Helfer orchard-infra antwortet nicht.", "The helper orchard-infra does not answer.")));
            else if (code !== 0)
                wurzel.melde(m);
            wurzel._weiter();
        }
    }
    Ruf {
        id: pruefer
        onZeile: o => {
            const z = Object.assign({}, wurzel.zustand);
            z[o.geraet.id] = o.geraet;
            wurzel.zustand = z;
        }
        onFertig: (code, m) => {
            if (m !== "")
                wurzel.melde(m);
        }
    }
    LazyLoader {
        active: wurzel.an
        Scope {
            FileView {
                path: Einstellungen.zustandOrdner + "/infrastruktur.json"
                watchChanges: true
                printErrors: false
                onFileChanged: reload()
                onLoaded: {
                    try {
                        const o = JSON.parse(text()), z = {};
                        for (const g of o.geraete ?? [])
                            z[g.id] = g;
                        wurzel.zustand = z;
                        wurzel.zeit = o.zeit ?? 0;
                    } catch (e) {}
                }
            }
            FileView {
                path: Einstellungen.zustandOrdner + "/infrastruktur-ereignisse.json"
                watchChanges: true
                printErrors: false
                onFileChanged: reload()
                onLoaded: {
                    try {
                        wurzel.ereignisse = JSON.parse(text());
                    } catch (e) {}
                }
            }
            FileView {
                path: Einstellungen.zustandOrdner + "/infrastruktur-verlauf.json"
                watchChanges: true
                printErrors: false
                onFileChanged: reload()
                onLoaded: {
                    try {
                        wurzel.verlauf = JSON.parse(text());
                    } catch (e) {}
                }
            }
        }
    }
}
