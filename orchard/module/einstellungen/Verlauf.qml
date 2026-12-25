import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.dienste
import qs.bausteine

// Einstellungen → Datenschutz: Spuren auf diesem Gerät löschen, jede einzeln und mit Rückfrage.
ColumnLayout {
    id: wurzel

    property string erledigt: ""
    spacing: 2

    Process {
        id: leeren
        property string was: ""
        onExited: code => wurzel.erledigt = code === 0 ? was : ""
    }
    function leere(was) {
        if (leeren.running)
            return;
        leeren.was = was;
        leeren.command = ["orchard-system", "leere", was];
        leeren.running = true;
    }
    Timer {
        running: wurzel.erledigt !== ""
        interval: 3000
        onTriggered: wurzel.erledigt = ""
    }

    component Spur: Zeile {
        id: spur
        property string kennung: ""
        signal loesche
        zeile: wurzel.erledigt === kennung ? Sprache.t("Gelöscht", "Deleted") : ""
        Bestaetigen {
            text: Sprache.t("Löschen", "Delete")
            frage: Sprache.t("Löschen?", "Delete?")
            onBestaetigt: {
                spur.loesche();
                if (["zuletzt", "gespraeche", "vorschaubilder"].indexOf(spur.kennung) < 0)
                    wurzel.erledigt = spur.kennung;
            }
        }
    }

    Spur {
        kennung: "zuletzt"
        symbol: "history"
        titel: Sprache.t("Zuletzt geöffnete Dateien", "Recently opened files")
        onLoesche: wurzel.leere("zuletzt")
    }
    Spur {
        kennung: "suche"
        symbol: "search"
        titel: Sprache.t("Suchverlauf und häufige Treffer", "Search history and frequent results")
        onLoesche: {
            Einstellungen.setze("suche.zuletzt", []);
            Einstellungen.setze("suche.genutzt", {});
        }
    }
    Spur {
        kennung: "mitteilungen"
        symbol: "notifications"
        titel: Sprache.t("Mitteilungen", "Notifications")
        onLoesche: Mitteilungen.raeumeAuf()
    }
    Spur {
        kennung: "gespraeche"
        symbol: "forum"
        titel: Sprache.t("Gespräche mit dem Assistenten", "Conversations with the assistant")
        onLoesche: wurzel.leere("gespraeche")
    }
    Spur {
        kennung: "vorschaubilder"
        symbol: "photo_library"
        titel: Sprache.t("Vorschaubilder", "Thumbnails")
        onLoesche: wurzel.leere("vorschaubilder")
    }
}
