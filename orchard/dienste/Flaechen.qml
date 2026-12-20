pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland

// Welche Fläche ist offen? Immer nur eine. Tasten und Skripte benutzen:
//   qs -c orchard ipc call flaeche umschalten suche
Singleton {
    id: wurzel

    property string offen: ""
    property bool gesperrt: false // dann sieht niemand Karten und Widgets
    property string bildschirm: "" // wo sie aufging; die Maus darf danach auf den anderen wandern
    property string seite: "" // Unterseite, z. B. für die Einstellungen
    readonly property var bekannt: ["suche", "schnellzugriff", "bilder", "einstellungen", "ausschalten", "uebersicht", "programme"]

    function oeffne(name, unterseite) {
        if (bekannt.indexOf(name) < 0)
            return false;
        seite = unterseite || "";
        bildschirm = Hyprland.focusedMonitor?.name ?? "";
        offen = name;
        return true;
    }
    function schliesse() {
        offen = "";
        seite = "";
    }
    function umschalten(name) {
        if (offen === name)
            schliesse();
        else
            oeffne(name);
    }

    IpcHandler {
        target: "flaeche"
        function umschalten(name: string): void {
            wurzel.umschalten(name);
        }
        function oeffne(name: string): void {
            wurzel.oeffne(name);
        }
        function seite(name: string, unterseite: string): void {
            wurzel.oeffne(name, unterseite);
        }
        function schliesse(): void {
            wurzel.schliesse();
        }
        function offen(): string {
            return wurzel.offen;
        }
    }

    IpcHandler {
        target: "einstellung"
        function lies(name: string): string {
            return JSON.stringify(Einstellungen.wert(name));
        }
        // wert ist JSON: true, 12, "glas"
        function setze(name: string, wert: string): string {
            try {
                Einstellungen.setze(name, JSON.parse(wert));
                return "ok";
            } catch (e) {
                return "ungültig: " + e.message;
            }
        }
    }
}
