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
            erinnerung: Sprache.t("Erinnerung", "Reminder"),
            dateien_suchen: Sprache.t("Dateien suchen", "Search files"),
            einstellungen_suchen: Sprache.t("Einstellungen ansehen", "Look up settings"),
            einstellung_aendern: Sprache.t("Einstellung ändern", "Change setting"),
            timer: Sprache.t("Timer stellen", "Set timer"),
            befehl_vorschlagen: Sprache.t("Befehl im Terminal vorschlagen", "Suggest command in terminal"),
            lautstaerke: Sprache.t("Lautstärke", "Volume"),
            helligkeit: Sprache.t("Helligkeit", "Brightness"),
            wlan: Sprache.t("WLAN", "Wi-Fi"),
            bluetooth: Sprache.t("Bluetooth", "Bluetooth"),
            musik: Sprache.t("Musik steuern", "Control music"),
            musik_suchen: Sprache.t("Musik suchen und spielen", "Find and play music"),
            termine: Sprache.t("Termine ansehen", "Look at events"),
            termin_anlegen: Sprache.t("Termin eintragen", "Add event"),
            erinnerung_anlegen: Sprache.t("Erinnerung anlegen", "Add reminder"),
            notiz_anlegen: Sprache.t("Notiz anlegen", "Create note"),
            notizen_suchen: Sprache.t("Notizen durchsuchen", "Search notes"),
            fenster_liste: Sprache.t("Fenster ansehen", "List windows"),
            fenster_zeigen: Sprache.t("Fenster zeigen", "Show window"),
            fenster_schliessen: Sprache.t("Fenster schließen", "Close window"),
            datei_oeffnen: Sprache.t("Datei öffnen", "Open file"),
            wetter: Sprache.t("Wetter ansehen", "Check weather"),
            wecker: Sprache.t("Wecker stellen", "Set alarm"),
            merken: Sprache.t("Merken", "Remember"),
            app_finden: Sprache.t("App gesucht", "Looked for an app"),
            nachfragen: Sprache.t("Nachgefragt", "Asked back"),
            mails_lesen: Sprache.t("Mails gelesen", "Read mails"),
            mails_ordnen: Sprache.t("Mails sortiert", "Sorted mails"),
            mail_entwurf: Sprache.t("Mail-Entwurf", "Mail draft"),
            mail_senden: Sprache.t("Mail senden", "Send mail"),
            kalender_luecken: Sprache.t("Freie Zeit gesucht", "Found free time"),
            dateien_ordnen: Sprache.t("Dateien ordnen", "Organise files"),
            datei_ersetzen: Sprache.t("Datei bearbeiten", "Edit file"),
            systemcheck: Sprache.t("Laptop geprüft", "Checked laptop"),
            zusammenfassung: Sprache.t("Zusammenfassung", "Summary"),
            aufgabe_planen: Sprache.t("Aufgabe geplant", "Scheduled task"),
            meine_daten_suchen: Sprache.t("In deinen Daten gesucht", "Searched your data"),
            orchard_wissen: Sprache.t("Orchard nachgeschlagen", "Looked up Orchard"),
            skill_lesen: Sprache.t("Skill gelesen", "Read skill"),
            skill_erstellen: Sprache.t("Skill gebaut", "Built skill"),
            plugin_erstellen: Sprache.t("Plugin gebaut", "Built plugin")
        })
    function name(n) {
        return namen[n] ?? n;
    }
}
