pragma Singleton

import QtQuick
import Quickshell
import qs.dienste

// Lesbare Namen der Werkzeuge aus orchard-ki.
Singleton {
    readonly property var namen: ({
            system_zustand: Sprache.t("Systemzustand ansehen", "Check system state"),
            infrastruktur_zustand: Sprache.t("Zustand der Geräte ansehen", "Check device state"),
            datei_lesen: Sprache.t("Datei lesen", "Read file"),
            ordner_liste: Sprache.t("Ordner ansehen", "List folder"),
            protokoll_lesen: Sprache.t("System-Protokoll lesen", "Read system journal"),
            befehl_ausfuehren: Sprache.t("Befehl ausführen", "Run command"),
            datei_schreiben: Sprache.t("Datei schreiben", "Write file"),
            programm_oeffnen: Sprache.t("Programm öffnen", "Open app"),
            erinnerung: Sprache.t("Erinnerung", "Reminder")
        })
    function name(n) {
        return namen[n] ?? n;
    }
}
