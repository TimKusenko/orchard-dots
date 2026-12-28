pragma Singleton

import QtQuick
import Quickshell
import qs.dienste

// Was die Suche direkt tun kann. worte: weitere Begriffe, an: Zustand (undefined = kein Schalter),
// sicher: erst ein zweites Enter führt es aus, kachel: steht im leeren Feld zur Wahl.
Singleton {
    id: wurzel

    readonly property bool ruhe: Einstellungen.wert("mitteilungen.ruhe", false)
    readonly property var liste: [
        { id: "dunkel", symbol: Optik.dunkel ? "light_mode" : "dark_mode", de: Optik.dunkel ? "Helles Design" : "Dunkles Design", en: Optik.dunkel ? "Light mode" : "Dark mode", kurz: ["Dunkel", "Dark"], kachelSymbol: "dark_mode", worte: "dunkel hell modus nacht dark light mode theme", ohneStand: true, an: Optik.dunkel, kachel: true, bleibt: true, tue: () => Einstellungen.setze("optik.modus", Optik.dunkel ? "hell" : "dunkel") },
        { id: "wlan", da: Netz.wlanDa, symbol: Netz.wlanAn ? "wifi" : "wifi_off", de: Netz.wlanAn ? "WLAN ausschalten" : "WLAN einschalten", en: Netz.wlanAn ? "Turn Wi-Fi off" : "Turn Wi-Fi on", kurz: ["WLAN", "Wi-Fi"], worte: "wlan wifi wi-fi internet netz", an: Netz.wlanAn, kachel: true, bleibt: true, tue: () => Netz.schalte(!Netz.wlanAn) },
        { id: "bluetooth", da: !!Netz.bt, symbol: Netz.bt?.enabled ? "bluetooth" : "bluetooth_disabled", de: Netz.bt?.enabled ? "Bluetooth ausschalten" : "Bluetooth einschalten", en: Netz.bt?.enabled ? "Turn Bluetooth off" : "Turn Bluetooth on", kurz: ["Bluetooth", "Bluetooth"], worte: "bluetooth kopfhörer", an: Netz.bt?.enabled ?? false, kachel: true, bleibt: true, tue: () => Netz.bt.enabled = !Netz.bt.enabled },
        { id: "nachtlicht", da: Energie.nachtDa, symbol: "nightlight", de: Energie.nacht ? "Nachtlicht ausschalten" : "Nachtlicht einschalten", en: Energie.nacht ? "Turn night light off" : "Turn night light on", kurz: ["Nachtlicht", "Night light"], worte: "nachtlicht night light blaufilter warm", an: Energie.nacht, kachel: true, bleibt: true, tue: () => Energie.nacht = !Energie.nacht },
        { id: "ruhe", symbol: wurzel.ruhe ? "notifications_off" : "notifications", de: wurzel.ruhe ? "Mitteilungen wieder zeigen" : "Nicht stören", en: wurzel.ruhe ? "Show notifications again" : "Do not disturb", kurz: ["Nicht stören", "Do not disturb"], worte: "ruhe nicht stören mitteilungen do not disturb dnd", an: wurzel.ruhe, kachel: true, bleibt: true, tue: () => Einstellungen.setze("mitteilungen.ruhe", !wurzel.ruhe) },
        { id: "wach", symbol: "coffee", de: Energie.wach ? "Wieder schlafen dürfen" : "Wach bleiben", en: Energie.wach ? "Allow sleep again" : "Keep awake", kurz: ["Wach bleiben", "Keep awake"], worte: "wach kaffee bildschirm an keep awake caffeine", an: Energie.wach, kachel: true, bleibt: true, tue: () => Energie.wach = !Energie.wach },
        { id: "stumm", da: Ton.da, symbol: Ton.stumm ? "volume_up" : "volume_off", de: Ton.stumm ? "Ton einschalten" : "Ton stumm schalten", en: Ton.stumm ? "Unmute" : "Mute", kurz: ["Stumm", "Muted"], worte: "ton stumm laut lautstärke mute unmute sound volume", ohneStand: true, an: Ton.stumm, bleibt: true, tue: () => Ton.stummUm() },
        { id: "foto", symbol: "screenshot_region", de: "Bildschirmfoto", en: "Screenshot", hde: "Bereich aufziehen", hen: "Drag over an area", worte: "bildschirmfoto screenshot foto ausschnitt", kachel: true, tue: () => foto("bereich") },
        { id: "fotoganz", symbol: "screenshot_monitor", de: "Foto vom ganzen Bildschirm", en: "Screenshot of the whole screen", worte: "bildschirmfoto screenshot ganz", tue: () => foto("ganz") },
        { id: "bild", symbol: "wallpaper", de: "Hintergrund wechseln", en: "Change wallpaper", kurz: ["Hintergrund", "Wallpaper"], hde: "Bilder gleich hier durchblättern", hen: "Flip through the pictures right here", worte: "bild hintergrund wallpaper background", kachel: true, text: ">bild " },
        { id: "sperren", symbol: "lock", de: "Bildschirm sperren", en: "Lock the screen", kurz: ["Sperren", "Lock"], worte: "sperren lock", kachel: true, tue: () => Energie.sperren() },
        { id: "sperreAnpassen", symbol: "edit", de: "Sperrbildschirm anpassen", en: "Customise lock screen", worte: "sperrbildschirm anpassen uhr widgets lock screen customise customize", tue: () => Quickshell.execDetached(["qs", "-c", "orchard", "ipc", "call", "sperre", "anpassen"]) },
        { id: "schlafen", symbol: "bedtime", de: "Schlafen", en: "Sleep", hde: "Alles bleibt offen, der Computer braucht fast keinen Strom.", hen: "Everything stays open, the computer uses almost no power.", worte: "schlafen ruhezustand standby sleep suspend", kachel: true, tue: () => Energie.tue("schlafen") },
        { id: "neustart", symbol: "restart_alt", de: "Neu starten", en: "Restart", worte: "neustart neu starten reboot restart", sicher: true, tue: () => Energie.tue("neustart") },
        { id: "ausschalten", symbol: "power_settings_new", de: "Ausschalten", en: "Shut down", worte: "ausschalten herunterfahren shutdown power off", sicher: true, tue: () => Energie.tue("ausschalten") },
        { id: "abmelden", symbol: "logout", de: "Abmelden", en: "Log out", worte: "abmelden logout log out", sicher: true, tue: () => Energie.tue("abmelden") },
        { id: "uebersicht", da: Einstellungen.wert("uebersicht.an", true), symbol: "dashboard", de: "Übersicht", en: "Overview", worte: "übersicht dashboard kalender wetter", tue: () => Flaechen.oeffne("uebersicht") },
        { id: "schnellzugriff", da: Einstellungen.wert("schnellzugriff.an", true), symbol: "tune", de: "Schnellzugriff", en: "Quick access", worte: "schnellzugriff regler kontrollzentrum control", tue: () => Flaechen.oeffne("schnellzugriff") },
        { id: "programme", da: Einstellungen.wert("programme.an", true), symbol: "apps", de: "Alle Programme", en: "All apps", worte: "programme apps", tue: () => Flaechen.oeffne("programme") },
        { id: "assistent", da: Ki.an, symbol: "auto_awesome", de: "Assistent", en: "Assistant", worte: "assistent ki ai chat assistant", tue: () => Flaechen.oeffne("assistent") }
    ].filter(a => a.da !== false)

    readonly property var kacheln: liste.filter(a => a.kachel).slice(0, 8)

    // Das Foto wartet, bis die Suche nicht mehr im Bild ist.
    property string _foto: ""
    function foto(art) {
        _foto = art;
        warten.restart();
    }
    Timer {
        id: warten
        interval: Bewegung.schliessen + 120
        onTriggered: Quickshell.execDetached(["orchard-aufnahme", "foto", wurzel._foto])
    }
}
