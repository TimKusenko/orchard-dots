pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Wetter von open-meteo.com (frei, ohne Schlüssel). Ohne eingetragenen Ort gilt die Stadt der Zeitzone.
// Fragt nur, solange jemand hinschaut (gebraucht > 0), und höchstens alle 30 Minuten.
Singleton {
    id: wurzel

    property int gebraucht: 0
    readonly property bool an: Einstellungen.wert("wetter.an", true)
    readonly property string eingetragen: Einstellungen.wert("wetter.ort", "").trim()
    property string zone: "" // z. B. Europe/Vienna
    property bool _zoneGelesen: false
    readonly property bool ausZeitzone: eingetragen === "" && zone !== ""
    // Europe/Vienna → Vienna; „Etc/UTC" ist kein Ort.
    readonly property string ort: eingetragen !== "" ? eingetragen : /^(Etc\/|[^/]*$)/.test(zone) ? "" : zone.split("/").pop().replace(/_/g, " ")
    readonly property string frage: (eingetragen !== "" ? "" : zone + "|") + ort

    readonly property bool fahrenheit: Einstellungen.wert("wetter.einheit", "c") === "f"
    property var _roh: null // immer in °C und km/h; umgerechnet wird erst für die Anzeige
    readonly property bool da: an && ort !== "" && _roh !== null && _roh.frage === frage
    // { ort, land, zeit, grad, gefuehlt, feuchte, wind, windEinheit, richtung (Grad, woher), versatz (s zu UTC), code, tag, regen, uv, auf, unter,
    //   stunden: [{ uhr, grad, genau, code, tag, regen }], tage: [{ datum, code, hoch, tief, regen }] }
    readonly property var daten: {
        const r = _roh;
        if (!r)
            return null;
        return Object.assign({}, r, {
            grad: grad(r.grad),
            gefuehlt: grad(r.gefuehlt),
            wind: Math.round(fahrenheit ? r.wind * 0.6214 : r.wind),
            windEinheit: fahrenheit ? "mph" : "km/h",
            stunden: r.stunden.map(s => Object.assign({}, s, { grad: grad(s.grad), genau: fahrenheit ? s.grad * 1.8 + 32 : s.grad })),
            tage: r.tage.map(t => Object.assign({}, t, { hoch: grad(t.hoch), tief: grad(t.tief) }))
        });
    }

    property bool laedt: false
    property string fehler: ""
    property bool unbekannt: false // der Fehler ist: diesen Ort gibt es nicht
    property bool _netzFehler: false
    property int _lauf: 0
    property var _anfrage: null

    onFrageChanged: hole()
    onAnChanged: hole()
    onGebrauchtChanged: pruefe()

    function grad(c) {
        return Math.round(fahrenheit ? c * 1.8 + 32 : c);
    }
    function pruefe() {
        if (gebraucht > 0 && !laedt && fehler === "" && (!da || Date.now() - _roh.zeit > 1800000))
            hole();
    }
    function nochmal() {
        hole();
    }
    // Ein Vorschlag aus der Suche: Name und Stelle zusammen merken, damit „Linz" das richtige Linz bleibt.
    function waehle(p) {
        const name = [p.name, p.admin1 && p.admin1 !== p.name ? p.admin1 : p.country].filter(t => t).join(", ");
        Einstellungen.setze("wetter.punkt", { ort: name, name: p.name, breite: p.latitude, laenge: p.longitude });
        Einstellungen.setze("wetter.ort", name);
    }

    function hole() {
        const lauf = ++_lauf;
        _anfrage?.abort();
        fehler = "";
        unbekannt = _netzFehler = false;
        laedt = false;
        if (!an || ort === "" || gebraucht === 0)
            return;
        laedt = true;
        const p = Einstellungen.wert("wetter.punkt", {});
        if (eingetragen !== "" && p.ort === eingetragen && typeof p.breite === "number" && typeof p.laenge === "number") {
            _vorhersage({ name: p.name, latitude: p.breite, longitude: p.laenge }, lauf);
            return;
        }
        _finde(_versuche(ort), lauf);
    }
    // „1010 Wien" und „Linz Österreich" kennt die Ortssuche so nicht: nach und nach weniger Wörter fragen.
    function _versuche(text) {
        const ohne = text.replace(/\d+/g, " ").replace(/\s+/g, " ").trim();
        const w = ohne.split(/[\s,]+/).filter(t => t);
        const l = [text, text.split(",")[0].trim(), ohne];
        for (let i = w.length - 1; i > 0; i--)
            l.push(w.slice(0, i).join(" "));
        return l.filter((t, i) => t.length > 1 && l.indexOf(t) === i).slice(0, 5);
    }
    function _finde(versuche, lauf) {
        const name = versuche[0];
        if (name === undefined) {
            laedt = false;
            unbekannt = true;
            fehler = Sprache.t("„" + ort + "“ wurde nicht gefunden", "“" + ort + "” was not found");
            return;
        }
        _lade(_suchAdresse(name, 10), lauf, o => {
            const l = o.results ?? [];
            if (l.length === 0) {
                _finde(versuche.slice(1), lauf);
                return;
            }
            // Was beim Kürzen wegfiel (Land, Postleitzahl), entscheidet zwischen gleichnamigen Orten.
            const rest = ort.toLowerCase().split(/[\s,]+/).filter(t => t && name.toLowerCase().indexOf(t) < 0);
            const passt = p => (ausZeitzone && p.timezone === zone ? 5 : 0) + rest.filter(t => [p.country, p.admin1, p.admin2, p.country_code].concat(p.postcodes ?? []).some(x => x && x.toLowerCase().indexOf(t) >= 0)).length;
            _vorhersage(l.reduce((a, b) => passt(b) > passt(a) ? b : a), lauf);
        });
    }
    function _suchAdresse(name, zahl) {
        return "https://geocoding-api.open-meteo.com/v1/search?count=" + zahl + "&language=" + (Sprache.deutsch ? "de" : "en") + "&name=" + encodeURIComponent(name);
    }
    function _vorhersage(p, lauf) {
        const f = frage;
        _lade("https://api.open-meteo.com/v1/forecast?latitude=" + p.latitude.toFixed(2) + "&longitude=" + p.longitude.toFixed(2) + "&current=temperature_2m,apparent_temperature,relative_humidity_2m,weather_code,wind_speed_10m,wind_direction_10m,is_day&hourly=temperature_2m,weather_code,precipitation_probability,is_day&forecast_hours=25&daily=weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,sunrise,sunset,uv_index_max&forecast_days=7&timezone=auto", lauf, w => {
            const j = w.current, h = w.hourly, d = w.daily;
            _roh = {
                stand: 2,
                frage: f,
                ort: p.name,
                zeit: Date.now(),
                grad: j.temperature_2m,
                gefuehlt: j.apparent_temperature,
                feuchte: j.relative_humidity_2m,
                wind: j.wind_speed_10m,
                richtung: j.wind_direction_10m,
                versatz: w.utc_offset_seconds,
                code: j.weather_code,
                tag: j.is_day === 1,
                regen: d.precipitation_probability_max[0] ?? 0,
                uv: d.uv_index_max[0] ?? 0,
                auf: d.sunrise[0].slice(11, 16),
                unter: d.sunset[0].slice(11, 16),
                stunden: h.time.map((t, i) => ({ uhr: t.slice(11, 13), grad: i === 0 ? j.temperature_2m : h.temperature_2m[i], code: h.weather_code[i], tag: h.is_day[i] === 1, regen: h.precipitation_probability[i] ?? 0 })),
                tage: d.time.map((t, i) => ({ datum: t, code: d.weather_code[i], hoch: d.temperature_2m_max[i], tief: d.temperature_2m_min[i], regen: d.precipitation_probability_max[i] ?? 0 }))
            };
            laedt = false;
            datei.setText(JSON.stringify(_roh));
            if (luftAn)
                _luft(p, lauf, f);
        });
    }
    // Luft und Pollen vom selben Dienst, im selben Takt wie das Wetter. Fehlt etwas, bleibt das Wetter einfach ohne.
    // Pollen gibt es nur für Europa: außerhalb kommen nur Lücken, dann zeigt die Seite keine Pollen.
    function _luft(p, lauf, f) {
        const x = new XMLHttpRequest();
        x.timeout = 12000;
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE || lauf !== _lauf || x.status !== 200)
                return;
            try {
                nimm(JSON.parse(x.responseText));
            } catch (e) {}
        };
        x.open("GET", "https://air-quality-api.open-meteo.com/v1/air-quality?latitude=" + p.latitude.toFixed(2) + "&longitude=" + p.longitude.toFixed(2) + "&current=european_aqi,pm10,pm2_5,nitrogen_dioxide,ozone&hourly=" + pollenArten.map(x => x[0] + "_pollen").join(",") + "&forecast_hours=24&timezone=auto");
        x.send();
        function nimm(a) {
            if (!_roh || _roh.frage !== f)
                return;
            const c = a.current ?? {}, h = a.hourly ?? {};
            const zahl = v => typeof v === "number" && isFinite(v) ? v : null;
            const pollen = {};
            for (const art of pollenArten) {
                const l = (h[art[0] + "_pollen"] ?? []).map(zahl).filter(v => v !== null);
                pollen[art[0]] = l.length > 0 ? Math.max(...l) : null;
            }
            _roh = Object.assign({}, _roh, { luft: { aqi: zahl(c.european_aqi), pm25: zahl(c.pm2_5), pm10: zahl(c.pm10), no2: zahl(c.nitrogen_dioxide), o3: zahl(c.ozone), pollen: pollen } });
            datei.setText(JSON.stringify(_roh));
        }
    }
    readonly property bool luftAn: Einstellungen.wert("wetter.luft", true)
    // [Kennung beim Dienst, deutsch, englisch, Grenzen für gering/mäßig/hoch/sehr hoch in Körnern je m³]
    readonly property var pollenArten: [["alder", "Erle", "Alder", [1, 10, 50, 200]], ["birch", "Birke", "Birch", [1, 10, 50, 200]], ["grass", "Gräser", "Grass", [1, 5, 30, 100]], ["mugwort", "Beifuß", "Mugwort", [1, 5, 15, 50]], ["ragweed", "Ambrosie", "Ragweed", [1, 5, 15, 50]], ["olive", "Olive", "Olive", [1, 10, 50, 200]]]
    // 0 keine … 4 sehr hoch
    function pollenStufe(art, wert) {
        const g = pollenArten.find(x => x[0] === art)?.[3] ?? [1, 10, 50, 200];
        return wert === null || wert === undefined || wert < g[0] ? 0 : wert < g[1] ? 1 : wert < g[2] ? 2 : wert < g[3] ? 3 : 4;
    }
    function pollenWort(stufe) {
        return [Sprache.t("keine", "none"), Sprache.t("gering", "low"), Sprache.t("mäßig", "moderate"), Sprache.t("hoch", "high"), Sprache.t("sehr hoch", "very high")][stufe] ?? "";
    }
    // Europäischer Luftqualitätsindex: 0 gut … 5 extrem schlecht
    function luftStufe(aqi) {
        return aqi === null || aqi === undefined ? -1 : aqi < 20 ? 0 : aqi < 40 ? 1 : aqi < 60 ? 2 : aqi < 80 ? 3 : aqi < 100 ? 4 : 5;
    }
    function luftWort(stufe) {
        return [Sprache.t("Gut", "Good"), Sprache.t("Ordentlich", "Fair"), Sprache.t("Mäßig", "Moderate"), Sprache.t("Schlecht", "Poor"), Sprache.t("Sehr schlecht", "Very poor"), Sprache.t("Extrem schlecht", "Extremely poor")][stufe] ?? "";
    }
    function _lade(adresse, lauf, dann) {
        const x = new XMLHttpRequest();
        _anfrage = x;
        wache.restart();
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE || lauf !== _lauf)
                return;
            wache.stop();
            if (x.status !== 200) {
                _scheitert(x.status);
                return;
            }
            try {
                dann(JSON.parse(x.responseText));
            } catch (e) {
                _scheitert(-1);
            }
        };
        x.open("GET", adresse);
        x.send();
    }
    function _scheitert(status) {
        laedt = false;
        _netzFehler = status === 0;
        fehler = status === 0 ? Sprache.t("Keine Verbindung zum Wetterdienst", "Can’t reach the weather service") : status === 429 ? Sprache.t("Der Wetterdienst ist gerade überlastet", "The weather service is busy") : Sprache.t("Der Wetterdienst antwortet nicht richtig", "The weather service sent a bad reply") + (status > 0 ? " (" + status + ")" : "");
    }

    // Vorschläge beim Tippen: dann([{ name, admin1, country, latitude, longitude }]), null = keine Verbindung
    property int _suchLauf: 0
    function suche(text, dann) {
        const lauf = ++_suchLauf;
        if (text.trim().length < 2) {
            dann([]);
            return;
        }
        const x = new XMLHttpRequest();
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE || lauf !== _suchLauf)
                return;
            let l = null;
            try {
                if (x.status === 200)
                    l = JSON.parse(x.responseText).results ?? [];
            } catch (e) {}
            dann(l);
        };
        x.open("GET", _suchAdresse(text.trim(), 5));
        x.send();
    }

    // Wettercodes der WMO → Symbol und Wort
    function symbol(code, tag) {
        if (code === 0)
            return tag === false ? "clear_night" : "sunny";
        if (code <= 2)
            return tag === false ? "partly_cloudy_night" : "partly_cloudy_day";
        if (code === 3)
            return "cloud";
        if (code <= 48)
            return "foggy";
        if (code >= 95)
            return "thunderstorm";
        if (code >= 71 && code <= 77 || code === 85 || code === 86)
            return "weather_snowy";
        return "rainy";
    }
    function wort(code) {
        const w = code === 0 ? ["Klar", "Clear"] : code <= 2 ? ["Leicht bewölkt", "Partly cloudy"] : code === 3 ? ["Bewölkt", "Cloudy"] : code <= 48 ? ["Nebel", "Fog"] : code >= 95 ? ["Gewitter", "Thunderstorm"] : code >= 71 && code <= 77 || code === 85 || code === 86 ? ["Schnee", "Snow"] : code <= 57 ? ["Niesel", "Drizzle"] : ["Regen", "Rain"];
        return Sprache.t(w[0], w[1]);
    }

    Timer {
        id: wache
        interval: 12000
        onTriggered: {
            wurzel._lauf++;
            wurzel._anfrage?.abort();
            wurzel._scheitert(0);
        }
    }
    // Veraltetes erneuern; nach einem Fehler von selbst noch einmal versuchen, bei überlastetem Dienst erst später.
    Timer {
        interval: wurzel._netzFehler ? 60000 : wurzel.fehler !== "" ? 900000 : 300000
        running: wurzel.gebraucht > 0 && wurzel.an && wurzel.ort !== "" && !Flaechen.gesperrt && !wurzel.unbekannt
        repeat: true
        onTriggered: wurzel.fehler !== "" ? wurzel.hole() : wurzel.pruefe()
    }
    Process {
        running: wurzel.gebraucht > 0 && wurzel.an && wurzel.eingetragen === "" && !wurzel._zoneGelesen
        command: ["readlink", "-f", "/etc/localtime"]
        stdout: StdioCollector {
            onStreamFinished: {
                wurzel._zoneGelesen = true;
                wurzel.zone = (Quickshell.env("TZ") || "").replace(/^:/, "") || text.trim().replace(/^.*\/zoneinfo\/(posix\/|right\/)?/, "");
            }
        }
    }
    FileView {
        id: datei
        path: Einstellungen.zustandOrdner + "/wetter.json"
        blockLoading: true
        printErrors: false
        Component.onCompleted: {
            try {
                const alt = JSON.parse(text());
                if (alt.stand === 2)
                    wurzel._roh = alt;
            } catch (e) {}
        }
    }
}
