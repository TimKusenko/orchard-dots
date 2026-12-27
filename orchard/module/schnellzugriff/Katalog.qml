pragma Singleton

import QtQuick
import Quickshell
import qs.dienste
import "raster.js" as Raster

// Alle Kacheln für das Kontrollzentrum. Eine neue Kachel ist ein Eintrag in alle.
// Festes Raster aus vier Spalten: klein 1×1, breit 2×1, gross 2×2; Regler gehen über die ganze Breite.
// art: "" (Knopf), "regler", "musik", "akku". groessen: die erste ist die übliche.
// de/en: der lange Name (wie in der Suche). zeichen/name/zeile/an: was sie zeigt. tue: beim Drücken.
// seite: Unterseite dahinter (Rechtsklick oder lange drücken).
// da: geht es auf diesem Gerät? Wenn nicht, steht die Kachel grau da und grund sagt, warum.
Singleton {
    id: wurzel

    readonly property int spalten: 4
    // Musik steht vor der letzten Reihe: läuft etwas, rücken die drei Kacheln daneben, sonst bleibt nichts leer.
    readonly property var vorgabe: [
        { id: "wlan", groesse: "breit" }, { id: "bluetooth", groesse: "breit" },
        { id: "ruhe", groesse: "klein" }, { id: "nachtlicht", groesse: "klein" }, { id: "dunkel", groesse: "klein" }, { id: "wach", groesse: "klein" },
        { id: "helligkeit", groesse: "breit" }, { id: "ton", groesse: "breit" },
        { id: "musik", groesse: "gross" }, { id: "energieprofil", groesse: "breit" }, { id: "foto", groesse: "klein" }, { id: "timer", groesse: "klein" }
    ]

    readonly property var alle: [
        { id: "wlan", symbol: "wifi", de: "WLAN", en: "Wi-Fi", groessen: ["breit", "klein"], seite: "wlan",
            da: () => Netz.wlanDa || Netz.kabel !== null, grund: () => Sprache.t("Kein Netzwerkgerät gefunden", "No network device found"),
            zeichen: () => Netz.symbol,
            name: () => Netz.wlanDa ? Sprache.t("WLAN", "Wi-Fi") : Sprache.t("Kabel", "Wired"),
            zeile: () => Netz.netz ? Netz.netz.name : Netz.kabel ? (Netz.wlanDa ? Sprache.t("Über Kabel", "Using cable") : Sprache.t("Verbunden", "Connected")) : !Netz.wlanAn ? Sprache.t("Aus", "Off") : Sprache.t("Nicht verbunden", "Not connected"),
            an: () => Netz.wlanDa ? Netz.wlanAn : Netz.kabel !== null,
            tue: () => Netz.wlanDa && Netz.schalte(!Netz.wlanAn) },
        { id: "bluetooth", symbol: "bluetooth", de: "Bluetooth", en: "Bluetooth", groessen: ["breit", "klein"], seite: "bluetooth",
            da: () => Netz.btDa, grund: () => Sprache.t("Kein Bluetooth in diesem Gerät", "No Bluetooth in this device"),
            zeichen: () => !Netz.btAn ? "bluetooth_disabled" : Netz.btVerbunden.length > 0 ? "bluetooth_connected" : "bluetooth",
            zeile: () => !Netz.btAn ? Sprache.t("Aus", "Off") : Netz.btVerbunden.length > 1 ? Netz.btVerbunden.length + Sprache.t(" Geräte", " devices") : (Netz.btVerbunden.length > 0 ? Netz.btName(Netz.btVerbunden[0]) : Sprache.t("An", "On")),
            an: () => Netz.btAn, tue: () => Netz.schalteBt(!Netz.btAn) },
        { id: "vpn", symbol: "vpn_lock", de: "VPN", en: "VPN", groessen: ["breit", "klein"], seite: "vpn",
            da: () => Vpn.verbindungen.length > 0 || !Vpn.gelesen, grund: () => Sprache.t("Noch keine VPN-Verbindung – unter Einstellungen → VPN anlegen", "No VPN connection yet – add one under Settings → VPN"),
            zeichen: () => Vpn.aktiv ? "vpn_lock" : "vpn_key_off",
            zeile: () => Vpn.schaltet !== "" ? Sprache.t("Schaltet …", "Switching …") : Vpn.aktiv ? Vpn.aktive[0].name : Sprache.t("Aus", "Off"),
            an: () => Vpn.aktiv, tue: () => Vpn.umschalten() },
        { id: "flug", symbol: "flight", de: "Flugmodus", en: "Flight mode", groessen: ["klein", "breit"],
            da: () => Netz.wlanDa || Netz.btDa, grund: () => Sprache.t("Weder WLAN noch Bluetooth da", "Neither Wi-Fi nor Bluetooth here"),
            an: () => Netz.flug, tue: () => Netz.flugUm() },
        { id: "musik", art: "musik", symbol: "music_note", de: "Musik", en: "Music", groessen: ["gross"] },
        { id: "ton", art: "regler", symbol: "volume_up", de: "Ton", en: "Sound", groessen: ["breit"], seite: "ton",
            da: () => Ton.da, grund: () => Sprache.t("Kein Tonausgang gefunden", "No sound output found"),
            zeichen: () => Ton.symbol, an: () => !Ton.stumm, wert: () => Ton.stumm ? 0 : Ton.laut, setze: v => Ton.setze(v), tue: () => Ton.stummUm() },
        { id: "helligkeit", art: "regler", symbol: "light_mode", de: "Helligkeit", en: "Brightness", groessen: ["breit"], seite: "licht",
            da: () => Helligkeit.da, grund: () => Sprache.t("Bildschirm ohne regelbare Helligkeit", "Display brightness cannot be changed"),
            zeichen: () => Helligkeit.wert < 0.4 ? "brightness_low" : Helligkeit.wert < 0.75 ? "brightness_medium" : "brightness_high", an: () => true, wert: () => Helligkeit.wert, setze: v => Helligkeit.setze(v) },
        { id: "mikrofon", symbol: "mic", de: "Mikrofon", en: "Microphone", groessen: ["klein", "breit"], seite: "ton",
            da: () => Ton.mikroDa, grund: () => Sprache.t("Kein Mikrofon gefunden", "No microphone found"),
            zeichen: () => Ton.mikroStumm ? "mic_off" : "mic", zeile: () => Ton.mikroStumm ? Sprache.t("Stumm", "Muted") : Sprache.t("An", "On"),
            an: () => !Ton.mikroStumm, tue: () => Ton.mikroUm() },
        { id: "ruhe", symbol: "do_not_disturb_on", de: "Nicht stören", en: "Do not disturb", groessen: ["klein", "breit"],
            an: () => Mitteilungen.ruhe, tue: () => Einstellungen.setze("mitteilungen.ruhe", !Mitteilungen.ruhe) },
        { id: "nachtlicht", symbol: "nightlight", de: "Nachtlicht", en: "Night light", groessen: ["klein", "breit"], seite: "licht",
            da: () => Energie.nachtDa, grund: () => Sprache.t("Dafür fehlt das Programm hyprsunset", "Needs the program hyprsunset"),
            zeile: () => Energie.nacht ? Energie.waerme + " K" : Sprache.t("Aus", "Off"), an: () => Energie.nacht, tue: () => Energie.nacht = !Energie.nacht },
        { id: "dunkel", symbol: "dark_mode", de: "Dunkelmodus", en: "Dark mode", groessen: ["klein", "breit"],
            an: () => Optik.dunkel, tue: () => Einstellungen.setze("optik.modus", Optik.dunkel ? "hell" : "dunkel") },
        { id: "glas", symbol: "blur_on", de: "Glas-Stufe", en: "Glass level", groessen: ["klein", "breit"],
            zeile: () => ({ schlicht: Sprache.t("Schlicht", "Plain"), weich: Sprache.t("Weich", "Soft"), glas: Sprache.t("Glas", "Glass"), glasplus: Sprache.t("Glas Plus", "Glass Plus") })[Optik.stufe],
            an: () => Optik.glas, tue: () => { if (Einstellungen.wert("optik.material", "glas") !== "glas") { Einstellungen.setze("optik.material", "glas"); return } Einstellungen.setze("optik.stufe", Optik.stufen[(Optik.stufen.indexOf(Optik.stufe) + 1) % Optik.stufen.length]) } },
        { id: "wach", symbol: "coffee", de: "Wach bleiben", en: "Keep awake", groessen: ["klein", "breit"],
            an: () => Energie.wach, tue: () => Energie.wach = !Energie.wach },
        { id: "energieprofil", symbol: "balance", de: "Energieprofil", en: "Power mode", groessen: ["breit", "klein"], seite: "energie",
            da: () => Energie.profilDa, grund: () => Sprache.t("Dafür fehlt das Paket power-profiles-daemon", "Needs the package power-profiles-daemon"),
            zeichen: () => Energie.profil.symbol, zeile: () => Sprache.t(Energie.profil.de, Energie.profil.en), an: () => Energie.profil !== Energie.profile[1], tue: () => Energie.naechstesProfil() },
        { id: "akku", art: "akku", symbol: "battery_full", de: "Akku", en: "Battery", groessen: ["breit", "klein"], seite: "energie",
            da: () => Akku.da, grund: () => Sprache.t("Kein Akku in diesem Gerät", "No battery in this device") },
        { id: "timer", symbol: "timer", de: "Timer", en: "Timer", groessen: ["klein", "breit"], seite: "timer",
            zeile: () => Wecker.laeuft ? Werkzeuge.uhr(Wecker.rest) : Sprache.t("Aus", "Off"), an: () => Wecker.laeuft },
        { id: "foto", symbol: "screenshot_region", de: "Bildschirmfoto", en: "Screenshot", groessen: ["klein", "breit"],
            zeile: () => Sprache.t("Bereich wählen", "Choose an area"), tue: () => Werkzeuge.danach(["orchard-aufnahme", "foto", "bereich"]), rechts: () => Werkzeuge.danach(["orchard-app", "aufnahme"]) },
        { id: "fotoganz", symbol: "screenshot_monitor", de: "Foto vom ganzen Bildschirm", en: "Screenshot of the whole screen", groessen: ["klein", "breit"],
            zeile: () => Sprache.t("Foto machen", "Take a picture"), tue: () => Werkzeuge.danach(["orchard-aufnahme", "foto", "ganz"]) },
        { id: "aufnahme", symbol: "screen_record", de: "Bildschirm aufnehmen", en: "Record screen", groessen: ["klein", "breit"],
            da: () => Werkzeuge.hat("wf-recorder"), grund: () => Sprache.t("Dafür fehlt das Paket wf-recorder", "Needs the package wf-recorder"),
            zeichen: () => Werkzeuge.nimmtAuf ? "stop_circle" : "screen_record", zeile: () => Werkzeuge.nimmtAuf ? Sprache.t("Läuft – antippen beendet", "Running – tap to stop") : Sprache.t("Bereit", "Ready"),
            an: () => Werkzeuge.nimmtAuf, tue: () => Werkzeuge.aufnahmeUm() },
        { id: "farbe", symbol: "colorize", de: "Farbe aufnehmen", en: "Pick a colour", groessen: ["klein", "breit"],
            da: () => Werkzeuge.hat("hyprpicker"), grund: () => Sprache.t("Dafür fehlt das Paket hyprpicker", "Needs the package hyprpicker"),
            zeile: () => Sprache.t("In die Zwischenablage", "To the clipboard"), tue: () => Werkzeuge.danach(["hyprpicker", "-a"]) },
        { id: "bild", symbol: "wallpaper", de: "Hintergrund wechseln", en: "Change wallpaper", groessen: ["klein", "breit"],
            zeile: () => Werkzeuge.bildName, tue: () => Werkzeuge.naechstesBild(), rechts: () => Flaechen.oeffne("bilder") },
        { id: "tastatur", symbol: "keyboard", de: "Tastatur", en: "Keyboard", groessen: ["klein", "breit"],
            da: () => Werkzeuge.belegungen > 1, grund: () => Sprache.t("Nur eine Tastaturbelegung eingerichtet", "Only one keyboard layout set up"),
            zeile: () => Werkzeuge.belegung, tue: () => Werkzeuge.naechsteBelegung() },
        { id: "sperren", symbol: "lock", de: "Bildschirm sperren", en: "Lock the screen", groessen: ["klein", "breit"], tue: () => {
                Flaechen.schliesse();
                Energie.sperren();
            } },
        { id: "schlafen", symbol: "bedtime", de: "Schlafen", en: "Sleep", groessen: ["klein", "breit"], tue: () => {
                Flaechen.schliesse();
                Energie.tue("schlafen");
            } },
        { id: "ausschalten", symbol: "power_settings_new", de: "Ausschalten", en: "Shut down", groessen: ["klein", "breit"], tue: () => Flaechen.oeffne("ausschalten") },
        { id: "dateien", symbol: "folder", de: "Dateien", en: "Files", groessen: ["klein", "breit"], tue: () => Werkzeuge.danach(["orchard-oeffne", "dateien"]) },
        { id: "terminal", symbol: "terminal", de: "Terminal", en: "Terminal", groessen: ["klein", "breit"], tue: () => Werkzeuge.danach(["orchard-oeffne", "terminal"]) },
        { id: "browser", symbol: "language", de: "Browser", en: "Browser", groessen: ["klein", "breit"], tue: () => Werkzeuge.danach(["orchard-oeffne", "browser"]) },
        { id: "suche", symbol: "search", de: "Suche", en: "Search", groessen: ["klein", "breit"], tue: () => Flaechen.oeffne("suche"),
            da: () => Einstellungen.wert("suche.an", true), grund: () => Sprache.t("Ist in den Einstellungen aus", "Turned off in the settings") },
        { id: "programme", symbol: "apps", de: "Alle Programme", en: "All apps", groessen: ["klein", "breit"], tue: () => Flaechen.oeffne("programme"),
            da: () => Einstellungen.wert("programme.an", true), grund: () => Sprache.t("Ist in den Einstellungen aus", "Turned off in the settings") },
        { id: "assistent", symbol: "auto_awesome", de: "Assistent", en: "Assistant", groessen: ["klein", "breit"], tue: () => Flaechen.oeffne("assistent"),
            da: () => Einstellungen.wert("assistent.an", false), grund: () => Sprache.t("Ist in den Einstellungen aus", "Turned off in the settings") },
        { id: "einstellungen", symbol: "settings", de: "Einstellungen", en: "Settings", groessen: ["klein", "breit"], tue: () => Flaechen.oeffne("einstellungen") }
    ]

    readonly property var gewaehlt: {
        const l = [], w = Einstellungen.wert("schnellzugriff.kacheln", vorgabe);
        for (const k of Array.isArray(w) ? w : vorgabe)
            if (k && karte(k.id) && !l.some(x => x.id === k.id))
                l.push({ id: k.id, groesse: karte(k.id).groessen.indexOf(k.groesse) >= 0 ? k.groesse : karte(k.id).groessen[0] });
        return l;
    }
    function karte(id) {
        return alle.find(k => k.id === id) ?? null;
    }
    function da(k) {
        return !k.da || k.da();
    }
    function name(k) {
        return k.name ? k.name() : Sprache.t(k.de, k.en);
    }
    function speichere(liste) {
        Einstellungen.setze("schnellzugriff.kacheln", liste.map(k => ({ id: k.id, groesse: k.groesse })));
    }
    // Plan für das Raster (siehe raster.js).
    function lege(liste) {
        return Raster.lege(liste.map(e => ({ id: e.id, art: karte(e.id)?.art ?? "", groesse: e.groesse })), spalten);
    }
}
