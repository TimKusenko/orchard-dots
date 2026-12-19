pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io

// Welche Fläche ist offen? Immer nur eine. Tasten und Skripte benutzen:
//   qs -c orchard ipc call flaeche umschalten suche
Singleton {
    id: wurzel

    property string offen: ""
    property string bildschirm: ""
    property string seite: "" // Unterseite, z. B. für die Einstellungen
    readonly property var bekannt: ["suche", "schnellzugriff", "bilder", "einstellungen", "ausschalten"]

    function oeffne(name, unterseite) {
        if (bekannt.indexOf(name) < 0)
            return false;
        seite = unterseite || "";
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
