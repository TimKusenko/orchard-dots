pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Wetter von open-meteo.com (frei, ohne Schlüssel). Ohne eingetragenen Ort fragt Orchard dort nie an.
Singleton {
    id: wurzel

    property int gebraucht: 0
    readonly property string ort: Einstellungen.wert("wetter.ort", "").trim()
    property var daten: null // { ort, zeit, grad, code, tag, hoch, tief, tage: [{ datum, code, hoch, tief }] }
    property string fehler: ""
    readonly property bool da: ort !== "" && daten !== null && daten.frage === ort
    property int _lauf: 0

    onOrtChanged: hole()
    onGebrauchtChanged: if (gebraucht === 1)
        pruefe()

    function pruefe() {
        if (gebraucht > 0 && ort !== "" && (!da || Date.now() - daten.zeit > 1800000))
            hole();
    }
    function hole() {
        fehler = "";
        if (ort === "" || gebraucht === 0)
            return;
        const lauf = ++_lauf, frage = ort;
        _lade("https://geocoding-api.open-meteo.com/v1/search?count=1&language=" + (Sprache.deutsch ? "de" : "en") + "&name=" + encodeURIComponent(frage), lauf, o => {
            const p = o.results?.[0];
            if (!p) {
                fehler = Sprache.t("Ort nicht gefunden", "Place not found");
                return;
            }
            _lade("https://api.open-meteo.com/v1/forecast?latitude=" + p.latitude.toFixed(2) + "&longitude=" + p.longitude.toFixed(2) + "&current=temperature_2m,weather_code,is_day&daily=weather_code,temperature_2m_max,temperature_2m_min&forecast_days=4&timezone=auto", lauf, w => {
                daten = {
                    frage: frage,
                    ort: p.name,
                    zeit: Date.now(),
                    grad: Math.round(w.current.temperature_2m),
                    code: w.current.weather_code,
                    tag: w.current.is_day === 1,
                    tage: w.daily.time.map((d, i) => ({ datum: d, code: w.daily.weather_code[i], hoch: Math.round(w.daily.temperature_2m_max[i]), tief: Math.round(w.daily.temperature_2m_min[i]) }))
                };
                datei.setText(JSON.stringify(daten));
            });
        });
    }
    function _lade(adresse, lauf, dann) {
        const x = new XMLHttpRequest();
        x.timeout = 10000;
        x.onreadystatechange = () => {
            if (x.readyState !== XMLHttpRequest.DONE || lauf !== _lauf)
                return;
            try {
                if (x.status !== 200)
                    throw new Error(String(x.status));
                dann(JSON.parse(x.responseText));
            } catch (e) {
                fehler = Sprache.t("Wetter nicht erreichbar", "Weather unavailable");
            }
        };
        x.open("GET", adresse);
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
        interval: 300000
        running: wurzel.gebraucht > 0 && wurzel.ort !== ""
        repeat: true
        onTriggered: wurzel.pruefe()
    }
    FileView {
        id: datei
        path: Einstellungen.zustandOrdner + "/wetter.json"
        blockLoading: true
        printErrors: false
        Component.onCompleted: {
            try {
                wurzel.daten = JSON.parse(text());
            } catch (e) {}
        }
    }
}
