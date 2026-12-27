import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.module.einstellungen
import "Treffer.js" as Treffer
import "Einheiten.js" as Einheiten

// Macht aus dem getippten Text die Liste der Treffer. Ein Treffer:
// k (Kennung), art, gruppe (Überschrift), titel, zeile, bild | symbol | zeichen, farbe, rechts, gross,
// tue() mit name; zwei() mit name2 (Strg+Enter); bleibt (Suche bleibt offen); wert (je nach art).
Scope {
    id: wurzel

    property string text: ""
    readonly property string roh: text.trim()
    readonly property string zeichen: roh !== "" && ">:?/=".includes(roh[0]) ? roh[0] : ""
    readonly property string frage: zeichen === "" ? roh : roh.slice(1).trim()
    // „>bild strand" und „hintergrund": die Bilder selbst
    readonly property var bildFrage: /^(>?)\s*(bild|bilder|hintergrund|hintergrundbild|wallpaper)(?:\s+(.*))?$/i.exec(roh)
    property string sicher: "" // Kennung, die noch ein zweites Enter braucht
    signal setze(string text)
    onTextChanged: sicher = ""
    property real _seit: 0
    // Erst fragen, dann tun. Ein Doppelklick ist keine Bestätigung.
    function bestaetige(k, tue) {
        if (sicher !== k) {
            sicher = k;
            _seit = Date.now();
        } else if (Date.now() - _seit >= 400) {
            Flaechen.schliesse();
            tue();
        }
    }

    readonly property var ordnung: ["rechnen", "programme", "fenster", "aktionen", "einstellungen", "dateien", "assistent", "web"]
    readonly property var an: Einstellungen.wert("suche.gruppen", ordnung)
    readonly property var namen: ({
            rechnen: Sprache.t("Rechnen", "Calculator"),
            programme: Sprache.t("Programme", "Apps"),
            fenster: Sprache.t("Offene Fenster", "Open windows"),
            aktionen: Sprache.t("Aktionen", "Actions"),
            einstellungen: Sprache.t("Einstellungen", "Settings"),
            dateien: Sprache.t("Dateien", "Files"),
            assistent: Sprache.t("Assistent", "Assistant"),
            web: Sprache.t("Internet", "Web")
        })

    Dateisuche {
        id: platte
        an: wurzel.zeichen === "/" || wurzel.zeichen === "" && wurzel.roh.length >= 3 && wurzel.an.indexOf("dateien") >= 0 && !wurzel.bildFrage
        frage: an ? wurzel.frage : ""
    }
    readonly property alias dateisuche: platte
    Bilderliste {
        id: bilderliste
        an: wurzel.bildFrage !== null
    }
    readonly property alias bilder: bilderliste
    readonly property bool emojisAn: Einstellungen.wert("suche.emojis", true)
    property var _emojis: []
    FileView {
        path: wurzel.zeichen === ":" && wurzel.emojisAn || wurzel._emojis.length > 0 ? Quickshell.shellPath("texte/emojis.txt") : ""
        printErrors: false
        onLoaded: wurzel._emojis = Treffer.liesEmojis(text())
    }
    readonly property var emojis: zeichen === ":" && emojisAn ? Treffer.emojis(_emojis, frage, frage === "" ? 400 : 120) : []

    // ── Zahlen ──
    function zahl(v) {
        if (v !== 0 && (Math.abs(v) < 1e-6 || Math.abs(v) >= 1e15))
            return v.toPrecision(8).replace(/\.?0+(e|$)/, "$1").replace(".", Sprache.deutsch ? "," : ".");
        return v.toLocaleString(Sprache.gebiet, "f", Treffer.stellen(v));
    }
    function kopiere(t) {
        Quickshell.clipboardText = t;
    }
    // Ohne Tausenderpunkte, damit es überall eingefügt werden kann.
    function blank(v) {
        return String(parseFloat(v.toPrecision(12))).replace(".", Sprache.deutsch ? "," : ".");
    }
    function rechnen(t) {
        const m = Einheiten.rechneUm(t);
        if (m) {
            const e = x => Einheiten.name(x, Sprache.deutsch), r = v => parseFloat(v.toPrecision(7));
            return [_zahlTreffer(r(m.wert), e(m.einheit), zahl(m.menge) + " " + e(m.von), m.alle.slice(0, 5).map(a => [e(a[1]), zahl(r(a[0]))]))];
        }
        const v = Treffer.rechne(t);
        if (v === null)
            return [];
        const mehr = [];
        if (Number.isInteger(v) && Math.abs(v) < 2 ** 48) {
            mehr.push([Sprache.t("Hexadezimal", "Hexadecimal"), "0x" + v.toString(16).toUpperCase()], [Sprache.t("Binär", "Binary"), v.toString(2)]);
        } else {
            mehr.push([Sprache.t("Gerundet", "Rounded"), blank(Math.round(v * 100) / 100)], [Sprache.t("In Prozent", "As percent"), blank(v * 100) + " %"]);
        }
        return [_zahlTreffer(parseFloat(v.toPrecision(12)), "", t.replace(/=\s*$/, "").trim(), mehr)];
    }
    function _zahlTreffer(v, einheit, aufgabe, mehr) {
        return { k: "zahl", art: "rechnen", s: 2000, titel: zahl(v) + (einheit ? " " + einheit : ""), zeile: aufgabe + " =", symbol: einheit ? "straighten" : "calculate", wert: mehr, umrechnung: einheit !== "",
            name: Sprache.t("Kopieren", "Copy"), tue: () => kopiere(blank(v)),
            name2: Sprache.t("Weiterrechnen", "Keep calculating"), zwei: () => setze(blank(v) + " "), bleibt2: true };
    }

    // ── Programme und Fenster ──
    function programme(t) {
        const genutzt = Einstellungen.wert("suche.genutzt", {}), zuletzt = Einstellungen.wert("suche.zuletzt", []);
        return Treffer.programme(Programme.alle, t, Math.max(3, Math.min(20, Einstellungen.wert("suche.treffer", 6))), genutzt, zuletzt).map(p => ({
            k: "p:" + p.id, art: "programm", s: Treffer.programmPunkte(p, t) + Treffer.beliebt(p.id, genutzt, zuletzt), titel: p.name, zeile: p.genericName || p.comment, bild: Programme.symbol(p), wert: p,
            name: Sprache.t("Öffnen", "Open"), tue: () => Programme.starteGezaehlt(p),
            name2: p.actions?.[0]?.name ?? "", zwei: () => p.actions[0].execute()
        }));
    }
    function offene(t) {
        return Treffer.ordne(Programme.fenster.map(f => ({ f: f, p: Programme.eintrag(f.appId) })).map(x => Object.assign(x, { s: Math.max(Treffer.punkte(x.f.title, t), Treffer.punkte(x.p?.name, t)) * 0.95 })).filter(x => x.s >= 200)).slice(0, 4).map((x, i) => ({
            k: "f:" + i + x.f.appId + x.f.title, art: "fenster", s: x.s, titel: x.f.title || x.f.appId, zeile: x.p?.name ?? x.f.appId, bild: Programme.symbol(x.p, x.f.appId), wert: x.f,
            name: Sprache.t("Hinwechseln", "Switch to it"), tue: () => x.f.activate(),
            name2: Sprache.t("Schließen", "Close"), zwei: () => x.f.close()
        }));
    }

    // ── Aktionen und Einstellungen ──
    // Die Wörter der anderen Sprache gelten auch, aber ohne Tippfehler.
    function beide(de, en, t) {
        const andere = Treffer.punkte(Sprache.t(en ?? "", de), t);
        return Math.max(Treffer.punkte(Sprache.t(de, en), t), andere >= 420 ? andere * 0.95 : 0);
    }
    function aktionen(t) {
        return Treffer.ordne(Aktionen.liste.map(a => ({ a: a, s: t === "" ? 300 : Math.max(beide(a.de, a.en, t), ...a.worte.split(" ").map(w => Treffer.punkte(w, t) * 0.85)) * 0.97 })).filter(x => x.s >= 200)).map(x => {
            const a = x.a, k = "a:" + a.id, wartet = sicher === k;
            return { k: k, art: "aktion", s: x.s, titel: Sprache.t(a.de, a.en), zeile: wartet ? Sprache.t("Noch einmal Enter, dann geht es los.", "Press Enter once more to go ahead.") : Sprache.t(a.hde ?? "", a.hen ?? ""), symbol: a.symbol, wert: a, dringend: wartet,
                leuchtet: a.an === true && !a.ohneStand, rechts: a.an === undefined || a.ohneStand ? "" : a.an ? Sprache.t("an", "on") : Sprache.t("aus", "off"),
                name: a.sicher && !wartet ? Sprache.t("Auswählen", "Choose") : Sprache.t("Ausführen", "Run"), bleibt: a.bleibt || a.text !== undefined || a.sicher === true,
                tue: () => a.text !== undefined ? setze(a.text) : a.sicher ? bestaetige(k, a.tue) : a.tue() };
        });
    }
    function gilt(p) {
        // wenn ist eine Bedingung ["name", werte …] oder eine Liste davon (wie in Punkt.qml).
        return p.art !== "gruppe" && (!p.wenn || (typeof p.wenn[0] === "string" ? [p.wenn] : p.wenn).every(b => b.slice(1).indexOf(Einstellungen.wert(b[0])) >= 0));
    }
    function stand(p) {
        const w = p.w ? Einstellungen.wert(p.w) : undefined;
        if (p.art === "schalter")
            return w ? Sprache.t("an", "on") : Sprache.t("aus", "off");
        if (p.art === "regler")
            return w + (p.einheit ? " " + p.einheit : "");
        const x = p.art === "wahl" ? p.werte.find(v => v[0] === w) : null;
        return x ? Sprache.t(x[1], x[2]) : "";
    }
    function einstellungen(t, max) {
        const l = [];
        for (const s of Seiten.liste) {
            const seite = beide(s.de, s.en, t);
            if (seite >= 200)
                l.push({ k: "s:" + s.id, art: "seite", s: seite * 0.85, titel: Sprache.t(s.de, s.en), zeile: Sprache.t("Alle Einstellungen dazu", "All settings for this"), symbol: s.symbol, farbe: s.farbe, wert: s, name: Sprache.t("Öffnen", "Open"), tue: () => Flaechen.oeffne("einstellungen", s.id) });
            for (const p of s.punkte) {
                const x = Math.max(beide(p.de, p.en, t), t.includes(" ") ? Treffer.punkte(s.de + " " + p.de, t) * 0.9 : 0) * 0.7;
                if (x >= 200 && gilt(p))
                    l.push({ k: "e:" + s.id + "/" + (p.w ?? p.de) + p.de, art: "punkt", s: x, titel: Sprache.t(p.de, p.en), zeile: Sprache.t(s.de, s.en), symbol: s.symbol, farbe: s.farbe, rechts: stand(p), wert: p,
                        name: Sprache.t("Dorthin springen", "Go there"), tue: () => Flaechen.oeffne("einstellungen", s.id + "/" + (p.w ?? "")),
                        name2: p.art === "schalter" ? Sprache.t("Umschalten", "Toggle") : "", zwei: () => Einstellungen.setze(p.w, !Einstellungen.wert(p.w)), bleibt2: true });
            }
        }
        return Treffer.ordne(l).slice(0, max);
    }

    // ── Dateien ──
    function dateien(t, max) {
        const l = platte.treffer.map(d => ({ d: d, s: t === "" ? d.zeit : Treffer.punkte(d.name, t) + (d.istOrdner ? 20 : 0) - 8 * d.pfad.split("/").length }));
        return Treffer.ordne(l).slice(0, max).map(x => {
            const d = x.d, ist = !d.istOrdner && platte.istBild(d.name);
            return { k: "d:" + d.pfad, art: "datei", s: t === "" ? 0 : Math.min(190, 3 + x.s * 0.2), titel: d.name, zeile: d.ordner.replace(platte.heim, "~"), bild: ist ? Bild.url(d.pfad) : platte.symbol(d), foto: ist, wert: d,
                name: Sprache.t("Öffnen", "Open"), tue: () => Quickshell.execDetached(d.istOrdner ? ["orchard-app", "dateien", d.pfad] : ["xdg-open", d.pfad]),
                name2: Sprache.t("Im Ordner zeigen", "Show in folder"), zwei: () => Quickshell.execDetached(["orchard-app", "dateien", d.pfad]) };
        });
    }

    // ── Internet, Assistent, Befehl ──
    readonly property string webVorlage: {
        const v = Einstellungen.wert("suche.webSeite", "https://duckduckgo.com/?q=%s");
        return /^https?:\/\/[^\s"']+$/.test(v) && v.includes("%s") ? v : "https://duckduckgo.com/?q=%s";
    }
    readonly property string webName: webVorlage.replace(/^https?:\/\/(www\.)?/, "").split("/")[0]
    function web(t) {
        const adresse = /^https?:\/\/\S+$/i.test(t) ? t : /^([a-z0-9-]+\.)+[a-z]{2,12}(\/\S*)?$/i.test(t) && !/\.(txt|md|pdf|jpe?g|png|webp|svg|gif|docx?|odt|ods|xlsx?|zip|tar|gz|mp[34]|json|py|sh|js|qml|lua|html?)$/i.test(t) ? "https://" + t : "";
        const ziel = adresse || webVorlage.split("%s").join(encodeURIComponent(t));
        return [{ k: "web", art: "web", s: adresse ? 900 : 2, titel: adresse ? t : Sprache.t("„" + t + "“", "“" + t + "”"), zeile: adresse ? Sprache.t("Adresse im Browser öffnen", "Open address in the browser") : Sprache.t("Suchen mit ", "Search with ") + webName, symbol: adresse ? "public" : "travel_explore", wert: ziel,
            name: adresse ? Sprache.t("Öffnen", "Open") : Sprache.t("Suchen", "Search"), tue: () => Quickshell.execDetached(["xdg-open", ziel]),
            name2: Sprache.t("Adresse kopieren", "Copy address"), zwei: () => kopiere(ziel) }];
    }
    function assistent(t, alle) {
        if (!Ki.an)
            return [];
        const l = Treffer.ordne(Ki.schnell.map(q => ({ q: q, s: t === "" ? 300 : Math.max(Treffer.punkte(Sprache.t(q.de, q.en), t), ...q.worte.split(" ").map(w => Treffer.punkte(w, t) * 0.8)) * 0.9 })).filter(x => x.s >= (alle ? 200 : 330))).slice(0, alle ? 10 : 2).map(x => ({
            k: "q:" + x.q.id, art: "auskunft", s: x.s, titel: Sprache.t(x.q.frageDe, x.q.frageEn), zeile: Sprache.t("Sofort beantwortet, ohne KI", "Answered right away, without AI"), symbol: x.q.symbol, wert: x.q,
            name: Sprache.t("Antwort zeigen", "Show answer"), tue: () => Ki.auskunft(x.q.id, true)
        }));
        if (t !== "")
            l.push({ k: "ki", art: "assistent", s: 1, titel: t, zeile: Ki.bereit ? Sprache.t("Fragen: ", "Ask: ") + Ki.womit : Sprache.t("Den Assistenten fragen", "Ask the assistant"), symbol: "auto_awesome", wert: t, name: Sprache.t("Fragen", "Ask"), tue: () => Ki.frage(t) });
        return l;
    }
    function befehl(t) {
        return t === "" ? [] : [{ k: "befehl", art: "befehl", s: 500, titel: t, zeile: Sprache.t("Als Befehl ausführen", "Run as a command"), symbol: "terminal", wert: t,
            name: Sprache.t("Ausführen", "Run"), tue: () => Quickshell.execDetached(["sh", "-c", t]),
            name2: Sprache.t("Im Terminal", "In the terminal"), zwei: () => Quickshell.execDetached(["kitty", "--hold", "sh", "-c", t]) }];
    }

    function _mit(liste, gruppe) {
        return liste.map(e => Object.assign({ gruppe: namen[gruppe] ?? gruppe }, e));
    }
    // Der beste Treffer kommt groß nach vorn, der Rest bleibt nach Gruppen geordnet.
    function _bester(liste) {
        if (liste.length === 0)
            return liste;
        const b = liste.reduce((a, e) => e.s > a.s ? e : a);
        return [Object.assign({}, b, { gross: true, gruppe: "" })].concat(liste.filter(e => e !== b));
    }
    readonly property var liste: {
        const t = frage;
        if (roh === "" || zeichen === ":")
            return [];
        if (bildFrage) {
            const streifen = { k: "bilder", art: "bilder", s: 3000, gruppe: "", titel: Sprache.t("Hintergrundbild", "Wallpaper"), wert: bildFrage[3] ?? "", name: Sprache.t("Als Hintergrund nehmen", "Use as wallpaper"), name2: Sprache.t("Zur großen Auswahl", "Open the gallery"), zwei: () => Flaechen.oeffne("bilder") };
            return bildFrage[1] ? [streifen] : [streifen].concat(_mit(aktionen(bildFrage[2]).filter(a => a.k !== "a:bild").slice(0, 2), "aktionen"), _mit(einstellungen(bildFrage[2], 3), "einstellungen"));
        }
        if (zeichen === ">") {
            const a = _mit(aktionen(t), "aktionen"), b = _mit(befehl(t), Sprache.t("Befehl", "Command"));
            return t === "" ? a : _bester(a.concat(b));
        }
        if (zeichen === "=")
            return _bester(rechnen(t));
        if (zeichen === "/")
            return _mit(dateien(t, 30), t === "" ? Sprache.t("Zuletzt geändert", "Recently changed") : "dateien");
        if (zeichen === "?")
            return t === "" ? _mit(assistent(t, true), Sprache.t("Fragen an diesen Computer", "Questions to this computer")) : _bester(assistent(t, true).map(e => e.k === "ki" ? Object.assign(e, { s: 900 }) : e).map(e => Object.assign({ gruppe: Sprache.t("Ohne KI", "Without AI") }, e)));
        const l = [];
        for (const g of an)
            switch (g) {
            case "rechnen":
                l.push(..._mit(rechnen(t), g));
                break;
            case "programme":
                l.push(..._mit(programme(t), g));
                break;
            case "fenster":
                l.push(..._mit(offene(t), g));
                break;
            case "aktionen":
                l.push(..._mit(aktionen(t).slice(0, 4), g));
                break;
            case "einstellungen":
                l.push(..._mit(einstellungen(t, 5), g));
                break;
            case "dateien":
                l.push(..._mit(dateien(t, 5), g));
                break;
            case "assistent":
                l.push(..._mit(assistent(t, false), g));
                break;
            case "web":
                l.push(..._mit(web(t), g));
                break;
            }
        return _bester(l);
    }
}
