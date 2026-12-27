.pragma library
// Temperaturfühler und Akku aus /sys, gelesen von Messung.qml (ein kleines sh, solange „Leistung“ zu sehen ist).
// Zeilen: „hwmon|chip|beschriftung|milligrad|kritisch“, „zone|typ||milligrad|“, „akku|name|schlüssel|wert|“.
// Hier nur Rechnen und Benennen, damit es ohne Oberfläche prüfbar ist (tests/monitor_test.js).

// Ausgabe von „grep -sH '' …“ über die /sys-Dateien (ein Aufruf statt vieler cat) → die Zeilen oben.
function zeilen(text) {
    const hw = {}, zonen = {}, ps = {};
    const nr = k => Number(k.replace(/\D/g, ""));
    for (const z of String(text || "").split("\n")) {
        const i = z.indexOf(":");
        if (i < 0)
            continue;
        const p = z.slice(0, i), v = z.slice(i + 1).trim();
        let m;
        if ((m = /\/class\/hwmon\/(hwmon\d+)\/(name|temp(\d+)_(input|label|crit))$/.exec(p))) {
            const h = hw[m[1]] = hw[m[1]] || { name: "", t: {} };
            if (m[2] === "name")
                h.name = v;
            else
                (h.t[m[3]] = h.t[m[3]] || {})[m[4]] = v;
        } else if ((m = /\/class\/thermal\/(thermal_zone\d+)\/(type|temp)$/.exec(p)))
            (zonen[m[1]] = zonen[m[1]] || {})[m[2]] = v;
        else if ((m = /\/class\/power_supply\/([^/]+)\/([a-z_]+)$/.exec(p)))
            (ps[m[1]] = ps[m[1]] || {})[m[2]] = v;
    }
    const aus = [];
    for (const k of Object.keys(hw).sort((a, b) => nr(a) - nr(b)))
        for (const n of Object.keys(hw[k].t).sort((a, b) => a - b)) {
            const t = hw[k].t[n];
            if (t.input !== undefined)
                aus.push(["hwmon", hw[k].name, t.label || "", t.input, t.crit || ""].join("|"));
        }
    for (const k of Object.keys(zonen).sort((a, b) => nr(a) - nr(b)))
        if (zonen[k].temp !== undefined)
            aus.push(["zone", zonen[k].type || "", "", zonen[k].temp, ""].join("|"));
    for (const k of Object.keys(ps).sort())
        if ((ps[k].type || "") === "Battery")
            for (const w of Object.keys(ps[k]))
                if (w !== "type")
                    aus.push(["akku", k, w, ps[k][w], ""].join("|"));
    return aus.join("\n");
}

const REIHE = ["prozessor", "grafik", "platte", "wlan", "akku", "chipsatz", "gehaeuse", "sonst", "kern"];

function art(chip, label) {
    const c = chip.toLowerCase(), l = label.toLowerCase();
    if (/^(coretemp|k10temp|zenpower|cpu[_-]?thermal|soc[_-]?thermal|x86_pkg_temp|cpu)$/.test(c))
        return /^core \d+$/.test(l) || /^tccd\d+$/.test(l) ? "kern" : "prozessor";
    if (/^(amdgpu|radeon|nouveau|i915|xe|gpu[_-]?thermal)$/.test(c))
        return "grafik";
    if (/^(nvme|drivetemp)$/.test(c))
        return "platte";
    if (/^(iwlwifi|ath\d+k|mt7\d+|rtw\d+|brcmfmac)/.test(c))
        return "wlan";
    if (/^(bat\d*|battery)$/.test(c))
        return "akku";
    if (/^pch_/.test(c))
        return "chipsatz";
    if (/^(acpitz|thinkpad|dell_smm|asus|acer|hp)/.test(c))
        return "gehaeuse";
    return "sonst";
}

function name(a, chip, label, de) {
    const t = (d, e) => de ? d : e;
    switch (a) {
    case "prozessor":
        return t("Prozessor", "Processor");
    case "kern": {
        const m = /(\d+)$/.exec(label);
        return /^tccd/i.test(label) ? t("Prozessor-Block ", "CPU die ") + (m ? m[1] : "") : t("Kern ", "Core ") + (m ? Number(m[1]) + 1 : "");
    }
    case "grafik":
        return t("Grafik", "Graphics");
    case "platte":
        return chip === "nvme" ? "SSD" : t("Festplatte", "Hard disk");
    case "wlan":
        return t("WLAN", "Wi-Fi");
    case "akku":
        return t("Akku", "Battery");
    case "chipsatz":
        return t("Chipsatz", "Chipset");
    case "gehaeuse":
        return t("Mainboard", "Mainboard");
    }
    return label ? chip + " " + label : chip;
}

// → [{ name, art, grad, krit }] sortiert: Prozessor zuerst, Kerne zuletzt. Thermische Zonen nur, wenn es kein hwmon gibt
// (sie zeigen meist dieselben Fühler noch einmal).
function fuehler(text, de) {
    const roh = [];
    for (const z of String(text || "").split("\n")) {
        const t = z.split("|");
        if (t.length < 4 || (t[0] !== "hwmon" && t[0] !== "zone"))
            continue;
        const grad = Number(t[3]) / 1000;
        if (!isFinite(grad) || grad <= -40 || grad >= 150 || t[3] === "")
            continue;
        roh.push({ quelle: t[0], chip: t[1].trim(), label: (t[2] || "").trim(), grad: grad, krit: Number(t[4]) / 1000 || 0 });
    }
    const mitHw = roh.some(x => x.quelle === "hwmon");
    const l = [], gesehen = {};
    for (const x of roh) {
        if (x.quelle === "zone" && mitHw)
            continue;
        // pro Chip nur der erste Wert ohne Beschriftung als Hauptwert (z. B. nvme meldet Composite + Sensor 1/2)
        const a = art(x.chip, x.label);
        if (a === "platte" && /^sensor/i.test(x.label))
            continue;
        let n = name(a, x.chip, x.label, de);
        gesehen[n] = (gesehen[n] || 0) + 1;
        if (gesehen[n] > 1)
            n += " " + gesehen[n];
        const krit = x.krit > 0 && x.krit < 150 ? x.krit : a === "platte" ? 70 : a === "akku" ? 55 : 95;
        l.push({ name: n, art: a, grad: Math.round(x.grad * 10) / 10, krit: krit });
    }
    // Zahl am Ende numerisch, damit „Kern 10“ hinter „Kern 9“ steht.
    const nr = s => Number((/(\d+)$/.exec(s) || [0, 0])[1]);
    l.sort((a, b) => REIHE.indexOf(a.art) - REIHE.indexOf(b.art) || a.name.replace(/\d+$/, "").localeCompare(b.name.replace(/\d+$/, "")) || nr(a.name) - nr(b.name));
    return l;
}

// Der eine Wert für die große Zahl: Prozessor, sonst der heißeste Fühler.
function haupt(liste) {
    if (!liste || liste.length === 0)
        return null;
    return liste.find(x => x.art === "prozessor") || liste.reduce((a, b) => b.grad > a.grad ? b : a);
}

// Wärmestufe 0 (kühl) … 3 (kritisch), aus dem Abstand zur kritischen Grenze.
function stufe(f) {
    if (!f)
        return 0;
    const r = f.grad / Math.max(1, f.krit);
    return r >= 0.95 ? 3 : r >= 0.82 ? 2 : r >= 0.6 ? 1 : 0;
}

// Akku aus /sys/class/power_supply/BAT*: → { name, prozent, status, gesundheit (0 = unbekannt), watt, restMin (0 = unbekannt),
// zyklen (-1 = unbekannt) } oder null. Energie in µWh, sonst Ladung in µAh mal Spannung.
function akku(text) {
    const w = {};
    let name = "";
    for (const z of String(text || "").split("\n")) {
        const t = z.split("|");
        if (t[0] !== "akku" || t.length < 4)
            continue;
        if (name === "")
            name = t[1];
        if (t[1] === name)
            w[t[2]] = t[3].trim();
    }
    if (name === "" || w.present === "0" || w.capacity === undefined)
        return null;
    const zahl = k => w[k] !== undefined && w[k] !== "" ? Number(w[k]) : NaN;
    const volt = zahl("voltage_now") / 1e6;
    const energie = k => {
        const e = zahl("energy_" + k);
        if (isFinite(e))
            return e / 1e6;
        const c = zahl("charge_" + k);
        return isFinite(c) && isFinite(volt) ? c / 1e6 * volt : NaN;
    };
    const jetzt = energie("now"), voll = energie("full"), neu = energie("full_design");
    let watt = zahl("power_now") / 1e6;
    if (!isFinite(watt)) {
        const strom = zahl("current_now") / 1e6;
        watt = isFinite(strom) && isFinite(volt) ? strom * volt : 0;
    }
    watt = Math.abs(watt);
    const status = (w.status || "Unknown").toLowerCase();
    let rest = 0;
    if (watt > 0.3 && isFinite(jetzt)) {
        if (status === "discharging")
            rest = jetzt / watt * 60;
        else if (status === "charging" && isFinite(voll))
            rest = Math.max(0, voll - jetzt) / watt * 60;
    }
    return {
        name: name,
        prozent: Math.max(0, Math.min(100, Math.round(zahl("capacity")))),
        status: status === "charging" ? "laedt" : status === "discharging" ? "entlaedt" : status === "full" ? "voll" : status === "not charging" ? "haelt" : "unbekannt",
        gesundheit: isFinite(voll) && isFinite(neu) && neu > 0 ? Math.min(100, Math.round(voll / neu * 100)) : 0,
        watt: Math.round(watt * 10) / 10,
        restMin: Math.round(rest),
        zyklen: isFinite(zahl("cycle_count")) && zahl("cycle_count") > 0 ? zahl("cycle_count") : -1
    };
}

function dauer(min, de) {
    if (!(min > 0))
        return "";
    const h = Math.floor(min / 60), m = Math.round(min % 60);
    return (h > 0 ? h + " h " : "") + m + " min";
}
