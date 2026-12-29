// node: Speicher.js – wer belegt den Arbeitsspeicher (an Speicher.js angehängt).
function gleich(a, b, was) {
    if (JSON.stringify(a) !== JSON.stringify(b))
        throw new Error(was + ": " + JSON.stringify(a) + " ≠ " + JSON.stringify(b));
}
const MB = 1024 * 1024;
const st = (pid, name, eltern) => pid + " (" + name + ") S " + eltern + " 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 0 1" + pid + " 0 0";
const roh = [
    "700",
    ["MemTotal:        8000000 kB", "MemFree:         2000000 kB", "MemAvailable:    5000000 kB", "Cached:          2500000 kB", "SwapTotal:       4000000 kB", "SwapFree:        3900000 kB"].join("\n"),
    ["/proc/500/smaps_rollup:Pss:              300000 kB", // Oberfläche
        "/proc/510/smaps_rollup:Pss:                5000 kB", // cava unter der Oberfläche
        "/proc/600/smaps_rollup:Pss:                2000 kB", // orchard-app musik (Hülle)
        "/proc/601/smaps_rollup:Pss:              150000 kB", // Musik
        "/proc/602/smaps_rollup:Pss:               40000 kB", // mpv unter Musik
        "/proc/700/smaps_rollup:Pss:              140000 kB", // Monitor (dieses Fenster)
        "/proc/800/smaps_rollup:Pss:               30000 kB", // orchard-mail Dienst (python)
        "/proc/801/smaps_rollup:Pss:                8000 kB", // mbsync darunter
        "/proc/900/smaps_rollup:Pss:              600000 kB", // firefox
        "/proc/901/smaps_rollup:Pss:              400000 kB", // firefox-Kind
        "/proc/950/smaps_rollup:Pss:               20000 kB", // xdg-desktop-portal
        "/proc/960/smaps_rollup:Pss:                3000 kB", // kitty
        "/proc/961/smaps_rollup:Pss:                2000 kB"  // zsh im kitty
    ].join("\n"),
    [st(1, "systemd", 0), st(400, "Hyprland", 1), st(450, "orchard-start", 1), st(500, "qs", 450), st(510, "cava", 500), st(600, "orchard-app", 400), st(601, "qs", 600),
        st(602, "mpv", 601), st(700, "qs", 400), st(800, "python3", 1), st(801, "mbsync", 800), st(900, "firefox", 400), st(901, "Isolated Web Co", 900),
        st(950, "xdg-desktop-por", 1), st(960, "kitty", 400), st(961, "zsh", 960), st(1000, "sshd", 1)].join("\n"),
    ["", "/proc/1/cmdline /sbin/init ", "/proc/450/cmdline bash /usr/bin/orchard-start ", "/proc/500/cmdline qs -c orchard ", "/proc/510/cmdline cava -p /tmp/x ",
        "/proc/600/cmdline bash /home/user/.local/bin/orchard-app musik ", "/proc/601/cmdline qs -p /home/user/.config/quickshell/orchard/musik.qml ",
        "/proc/602/cmdline mpv --no-video x ", "/proc/700/cmdline qs -p /home/user/.config/quickshell/orchard/monitor.qml ",
        "/proc/800/cmdline python3 /home/user/.local/bin/orchard-mail abrufen ", "/proc/801/cmdline mbsync -a ", "/proc/900/cmdline /usr/lib/firefox/firefox ",
        "/proc/901/cmdline /usr/lib/firefox/firefox -contentproc ", "/proc/950/cmdline /usr/lib/xdg-desktop-portal ", "/proc/960/cmdline kitty ", "/proc/961/cmdline -zsh "].join("\n")
].join("\n===\n");
const d = aufteilen(roh);
const k = kb => kb * 1024;
gleich([d.gesamt, d.belegt, d.zwischenspeicher, d.swap], [k(8000000), k(3000000), k(3000000), k(100000)], "Speicher aus meminfo");
gleich(d.oberflaeche, k(305000), "Oberfläche samt ihren Kindern");
gleich(d.apps, k(332000), "Apps: Musik mit Hülle und mpv, Monitor");
gleich(d.dienste, k(38000), "Dienst samt Kindern");
gleich(d.andere, k(1025000), "andere Programme");
gleich(d.system, k(3000000 - 305000 - 332000 - 38000 - 1025000), "Rest = System");
gleich(d.mitSystem, k(3000000 - 1025000), "Orchard mit System");
gleich(d.leerlauf, d.system + k(305000 + 38000), "Leerlauf");
gleich(d.selbst, k(140000), "dieses Fenster");
const t = s => d.teile.find(x => x.schluessel === s);
gleich(t("app:musik").datei, "/home/user/.config/quickshell/orchard/musik.qml", "Datei der App");
gleich(t("app:musik").prozesse.length, 3, "Hülle, Fenster, mpv");
gleich([t("app:monitor").selbst, t("app:monitor").schliessbar], [true, false], "Monitor schlägt sich nicht selbst vor");
gleich(t("andere:firefox").ram, k(1000000), "Browser in einer Zeile");
gleich(t("andere:xdg-desktop-por").schliessbar, false, "Hintergrund nicht vorschlagen");
gleich(t("oberflaeche:oberflaeche").schliessbar, false, "Oberfläche nie");
gleich(t("dienst:mail").schliessbar, false, "Dienste nicht");
gleich(t("andere:sshd"), undefined, "fremde Prozesse ohne PSS zählen nicht");
const v = vorschlaege(d);
gleich(v.liste.map(x => x.schluessel), ["andere:firefox", "app:musik"], "Vorschläge: groß zuerst, ab 10 MB");
gleich(v.summe, k(1000000 + 192000), "Summe der Vorschläge");
gleich([name(t("app:musik"), true), name(t("oberflaeche:oberflaeche"), false), name(t("dienst:mail"), true), name({ art: "dienst", id: "neu-ding" }, true)], ["Musik", "Desktop shell", "Mail-Abruf", "Neu Ding"], "Namen");
gleich([ziel(1.0, 1.8), ziel(1.7, 1.8), ziel(2, 1.8)], [0, 1, 2], "Ziel-Stufen");
gleich(aufteilen("kaputt"), null, "unvollständig");
// ohne MemAvailable (alter Kernel)
gleich(meminfo("MemTotal: 100 kB\nMemFree: 10 kB\nCached: 20 kB\nBuffers: 5 kB").verfuegbar, k(35), "Näherung ohne MemAvailable");
console.log("gut");
