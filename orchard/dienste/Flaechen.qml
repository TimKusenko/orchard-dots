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
    // Bildschirmname → true, solange die obere Leiste dort über einem Fenster weggeglitten ist (Leiste.qml).
    property var leisteWeg: ({})
    function setzeLeisteWeg(bildschirm, weg) {
        if ((leisteWeg[bildschirm] === true) === weg)
            return;
        const neu = Object.assign({}, leisteWeg);
        neu[bildschirm] = weg;
        leisteWeg = neu;
    }
    property string bildschirm: "" // wo sie aufging; die Maus darf danach auf den anderen wandern
    property string seite: "" // Unterseite, z. B. für die Einstellungen
    property bool perMaus: false // am Bildschirmrand aufgegangen: schließt, sobald die Maus weggeht
    property var gemerkt: ({}) // was Flächen über ihr Freigeben hinaus behalten (z. B. der letzte Reiter)
    readonly property bool leisteVoll: Einstellungen.wert("leiste.an", true) && Einstellungen.wert("leiste.lage", "oben") === "oben" && Einstellungen.wert("leiste.form", "voll") === "voll"
    readonly property int leisteHoehe: Math.max(24, Math.min(72, Einstellungen.wert("leiste.hoehe", 38)))
    // So viel Platz nimmt die Leiste oben bzw. unten weg (mit dem Abstand, wenn sie schwebt).
    readonly property int leistePlatz: !Einstellungen.wert("leiste.an", true) ? 0 : leisteHoehe + (Einstellungen.wert("leiste.form", "voll") === "voll" ? 0 : Einstellungen.wert("leiste.abstand", 8))
    readonly property int obenBelegt: Einstellungen.wert("leiste.lage", "oben") === "oben" ? leistePlatz : 0
    readonly property int untenBelegt: Einstellungen.wert("leiste.lage", "oben") === "unten" ? leistePlatz : 0
    readonly property var bekannt: ["suche", "schnellzugriff", "bilder", "einstellungen", "ausschalten", "uebersicht", "programme", "randlinks", "randrechts", "assistent", "mitteilungen", "eingabe", "kreis"]

    function an(name) {
        return ["suche", "schnellzugriff", "uebersicht", "programme", "assistent", "eingabe", "kreis"].indexOf(name) < 0 || Einstellungen.wert(name + ".an", true) && (name !== "eingabe" && name !== "kreis" || Einstellungen.wert("assistent.an", true));
    }
    function oeffne(name, unterseite) {
        if (bekannt.indexOf(name) < 0)
            return false;
        // Ausgeschaltet: statt nichts zu zeigen, dorthin, wo man es einschaltet.
        if (!an(name)) {
            unterseite = name;
            name = "einstellungen";
        }
        seite = unterseite || "";
        perMaus = false;
        bildschirm = Hypr.fokusSchirm;
        offen = name;
        return true;
    }
    // Vom Bildschirmrand aus: nur, wenn nichts anderes bewusst offen ist.
    function zeige(name, schirm) {
        if (gesperrt || !an(name) || offen === name || offen !== "" && !perMaus)
            return;
        if (!oeffne(name))
            return;
        bildschirm = schirm;
        perMaus = true;
    }
    function schliesse() {
        offen = "";
        seite = "";
        perMaus = false;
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
