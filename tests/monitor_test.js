// node: Fuehler.js – Fühler benennen, sortieren, Akku rechnen (an Fuehler.js angehängt).
function gleich(a, b, was) {
    if (JSON.stringify(a) !== JSON.stringify(b))
        throw new Error(was + ": " + JSON.stringify(a) + " ≠ " + JSON.stringify(b));
}
const sys = [
    "/sys/class/hwmon/hwmon2/name:nvme", "/sys/class/hwmon/hwmon2/temp1_input:38850", "/sys/class/hwmon/hwmon2/temp1_label:Composite",
    "/sys/class/hwmon/hwmon2/temp2_input:41850", "/sys/class/hwmon/hwmon2/temp2_label:Sensor 1", "/sys/class/hwmon/hwmon2/temp1_crit:84850",
    "/sys/class/hwmon/hwmon10/name:iwlwifi_1", "/sys/class/hwmon/hwmon10/temp1_input:43000",
    "/sys/class/hwmon/hwmon4/name:coretemp", "/sys/class/hwmon/hwmon4/temp1_input:52000", "/sys/class/hwmon/hwmon4/temp1_label:Package id 0",
    "/sys/class/hwmon/hwmon4/temp1_crit:100000", "/sys/class/hwmon/hwmon4/temp10_input:50000", "/sys/class/hwmon/hwmon4/temp10_label:Core 9",
    "/sys/class/hwmon/hwmon4/temp2_input:49000", "/sys/class/hwmon/hwmon4/temp2_label:Core 0",
    "/sys/class/hwmon/hwmon1/name:acpitz", "/sys/class/hwmon/hwmon1/temp1_input:27800", "/sys/class/hwmon/hwmon1/temp1_crit:119000",
    "/sys/class/thermal/thermal_zone0/type:x86_pkg_temp", "/sys/class/thermal/thermal_zone0/temp:52000",
    "/sys/class/power_supply/AC/type:Mains", "/sys/class/power_supply/AC/online:0",
    "/sys/class/power_supply/BAT0/type:Battery", "/sys/class/power_supply/BAT0/present:1", "/sys/class/power_supply/BAT0/capacity:64",
    "/sys/class/power_supply/BAT0/status:Discharging", "/sys/class/power_supply/BAT0/energy_now:26880000", "/sys/class/power_supply/BAT0/energy_full:42000000",
    "/sys/class/power_supply/BAT0/energy_full_design:48000000", "/sys/class/power_supply/BAT0/power_now:8400000", "/sys/class/power_supply/BAT0/cycle_count:213"
].join("\n");
const l = fuehler(zeilen(sys), true);
gleich(l.map(x => x.name), ["Prozessor", "SSD", "WLAN", "Mainboard", "Kern 1", "Kern 10"], "Namen und Reihe (Zonen fallen weg, Sensor 1 der SSD auch)");
gleich(l[0].grad, 52, "Grad");
gleich(l[1].krit, 84.85, "kritisch aus hwmon");
gleich(haupt(l).name, "Prozessor", "Hauptwert");
gleich(fuehler(zeilen(sys), false)[0].name, "Processor", "englisch");
gleich(stufe({ grad: 96, krit: 100 }), 3, "kritisch");
gleich(stufe({ grad: 40, krit: 100 }), 0, "kühl");
// nur thermische Zonen (manche ARM-Rechner): die gelten dann
const z = fuehler(zeilen("/sys/class/thermal/thermal_zone0/type:cpu-thermal\n/sys/class/thermal/thermal_zone0/temp:47000\n/sys/class/thermal/thermal_zone1/temp:-273000"), true);
gleich(z.map(x => [x.name, x.grad]), [["Prozessor", 47]], "Zonen ohne hwmon, Unsinn fällt weg");
gleich(haupt([]), null, "ohne Fühler");
const a = akku(zeilen(sys));
gleich([a.name, a.prozent, a.status, a.gesundheit, a.watt, a.restMin, a.zyklen], ["BAT0", 64, "entlaedt", 88, 8.4, 192, 213], "Akku entlädt");
gleich(dauer(a.restMin, true), "3 h 12 min", "Restzeit");
// Ladung statt Energie (µAh × V), lädt
const b = akku(["akku|BAT1|present|1", "akku|BAT1|capacity|50", "akku|BAT1|status|Charging", "akku|BAT1|charge_now|2000000", "akku|BAT1|charge_full|4000000",
    "akku|BAT1|charge_full_design|4000000", "akku|BAT1|voltage_now|12000000", "akku|BAT1|current_now|2000000"].join("\n"));
gleich([b.status, b.gesundheit, b.watt, b.restMin, b.zyklen], ["laedt", 100, 24, 60, -1], "Akku lädt über Ladung");
gleich(akku(""), null, "kein Akku");
gleich(akku("akku|BAT0|present|0\nakku|BAT0|capacity|0"), null, "Akku nicht eingesetzt");
console.log("gut");
