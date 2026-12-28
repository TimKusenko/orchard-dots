//@ pragma UseQApplication
//@ pragma AppId orchard-kalender
//@ pragma Env QT_QUICK_CONTROLS_STYLE=Basic
import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import qs.apps.kalender

// Kalender und Erinnerungen. Argument: „tag:JJJJ-MM-TT“, „aufgaben“ oder eine .ics-Datei zum Importieren.
ShellRoot {
    AppFenster {
        id: fenster
        titel: Sprache.t("Kalender", "Calendar")
        implicitWidth: 1180
        implicitHeight: 760
        minimumSize: Qt.size(760, 500)
        eigeneLeiste: true
        suche: true
        suchHinweis: Sprache.t("Termine suchen", "Search events")
        einstellungsSeite: "kalender"
        seitenTitel: kalApp.titel + (kalApp.unterTitel !== "" ? "  ·  " + kalApp.unterTitel : "")
        leiste: Seitenleiste {
            anchors.fill: parent
            kal: kalApp
        }
        aktionen: [
            Knopf {
                flach: true
                symbol: "chevron_left"
                visible: kalApp.ansicht !== "aufgaben"
                Accessible.name: Sprache.t("Zurück", "Back")
                onGedrueckt: kalApp.blaettere(-1)
            },
            Knopf {
                text: Sprache.t("Heute", "Today")
                visible: kalApp.ansicht !== "aufgaben"
                onGedrueckt: kalApp.heute()
            },
            Knopf {
                flach: true
                symbol: "chevron_right"
                visible: kalApp.ansicht !== "aufgaben"
                Accessible.name: Sprache.t("Weiter", "Forward")
                onGedrueckt: kalApp.blaettere(1)
            },
            Segmente {
                anchors.verticalCenter: parent.verticalCenter
                knapp: fenster.width < 1240
                wert: kalApp.ansicht
                werte: [["tag", "Tag", "Day", "view_day"], ["woche", "Woche", "Week", "view_week"], ["monat", "Monat", "Month", "calendar_view_month"], ["jahr", "Jahr", "Year", "calendar_today"], ["liste", "Liste", "List", "view_agenda"]]
                onGewaehlt: id => kalApp.ansicht = id
            },
            Knopf {
                flach: true
                symbol: kalApp.gleichtAb ? "sync" : "cloud_sync"
                visible: kalApp.konten.length > 0
                enabled: !kalApp.gleichtAb
                Accessible.name: Sprache.t("Jetzt abgleichen", "Sync now")
                onGedrueckt: kalApp.abgleich()
            },
            Knopf {
                symbol: "add"
                Accessible.name: Sprache.t("Neuer Termin", "New event")
                onGedrueckt: kalApp.ansicht === "aufgaben" ? kalApp.oeffneAufgabe({ uid: "", liste: kalApp.standardListe, titel: "", notiz: "", faellig: "", prioritaet: 0, markiert: false }) : kalApp.neuSchnell()
            }
        ]
        menues: [
            { id: "ablage", punkte: [
                    { id: "neu", de: "Neuer Termin", en: "New Event", taste: "Strg+N" },
                    { id: "neuKalender", de: "Neuer Kalender", en: "New Calendar" },
                    { id: "neueListe", de: "Neue Erinnerungsliste", en: "New Reminders List" },
                    { strich: true },
                    { id: "konto", de: "Konto hinzufügen …", en: "Add Account …" },
                    { id: "abgleich", de: "Jetzt abgleichen", en: "Sync Now", aus: kalApp.konten.length === 0 },
                    { strich: true },
                    { id: "import", de: "Importieren …", en: "Import …" }] },
            { id: "bearbeiten", punkte: [{ id: "loeschen", de: "Termin löschen", en: "Delete Event", taste: "Entf", aus: kalApp.gewaehlt === "" }] },
            { id: "darstellung", punkte: [
                    { id: "a.tag", de: "Tag", en: "Day", taste: "Strg+1", haken: kalApp.ansicht === "tag" },
                    { id: "a.woche", de: "Woche", en: "Week", taste: "Strg+2", haken: kalApp.ansicht === "woche" },
                    { id: "a.monat", de: "Monat", en: "Month", taste: "Strg+3", haken: kalApp.ansicht === "monat" },
                    { id: "a.jahr", de: "Jahr", en: "Year", taste: "Strg+4", haken: kalApp.ansicht === "jahr" },
                    { id: "a.liste", de: "Liste", en: "List", taste: "Strg+5", haken: kalApp.ansicht === "liste" },
                    { id: "a.aufgaben", de: "Erinnerungen", en: "Reminders", taste: "Strg+6", haken: kalApp.ansicht === "aufgaben" },
                    { strich: true },
                    { id: "heute", de: "Gehe zu heute", en: "Go to Today", taste: "T" },
                    { id: "zurueck", de: "Zurück", en: "Previous", taste: "←" },
                    { id: "weiter", de: "Weiter", en: "Next", taste: "→" }] }
        ]
        onMenuePunkt: id => {
            if (id.startsWith("a."))
                id === "a.aufgaben" ? kalApp.zeigeAufgaben(kalApp.liste) : kalApp.ansicht = id.slice(2);
            else if (id === "neu")
                kalApp.neuSchnell();
            else if (id === "neuKalender")
                kalApp.neuerKalender(false);
            else if (id === "neueListe")
                kalApp.neuerKalender(true);
            else if (id === "konto")
                kalApp.kontoBlatt();
            else if (id === "abgleich")
                kalApp.abgleich();
            else if (id === "import")
                kalApp.importiere("~/");
            else if (id === "loeschen")
                kalApp.loescheGewaehlten();
            else if (id === "heute")
                kalApp.heute();
            else if (id === "zurueck")
                kalApp.blaettere(-1);
            else if (id === "weiter")
                kalApp.blaettere(1);
        }
        onGerufen: arg => kalApp.gerufen(arg)
        Component.onCompleted: if (argument !== "")
            Qt.callLater(() => kalApp.gerufen(argument))
        Kalender {
            id: kalApp
            anchors.fill: parent
            focus: true
            suche: fenster.suchText
            onSuchenBeendet: fenster.suchText = ""
        }
        Shortcut {
            sequences: ["Ctrl+N"]
            onActivated: kalApp.neuSchnell()
        }
        Repeater {
            model: ["tag", "woche", "monat", "jahr", "liste", "aufgaben"]
            Item {
                required property string modelData
                required property int index
                Shortcut {
                    sequence: "Ctrl+" + (index + 1)
                    onActivated: modelData === "aufgaben" ? kalApp.zeigeAufgaben(kalApp.liste) : kalApp.ansicht = modelData
                }
            }
        }
    }
}
