import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine

// Einstellungen → Datenschutz: alles, was Orchard von sich aus ins Netz schickt, auf einen Blick und schaltbar.
// Es sind dieselben Einstellungen wie auf den Fachseiten; „Mehr“ springt dorthin.
ColumnLayout {
    id: wurzel

    spacing: 2
    readonly property var dienste: [
        { w: "wetter.an", an: true, symbol: "partly_cloudy_day", de: "Wetter", en: "Weather", hde: "Ort (Stadt der Zeitzone oder deine Eingabe) an open-meteo.com. Keine Ortung übers Netz.", hen: "Place (time zone city or your entry) to open-meteo.com. No network location.", ziel: "uebersicht/wetter.ort" },
        { w: "musik.liedtextNetz", an: false, symbol: "lyrics", de: "Liedtexte", en: "Lyrics", hde: "Titel und Künstler an lrclib.net.", hen: "Title and artist to lrclib.net.", ziel: "uebersicht/musik.liedtextNetz" },
        { w: "aktualisierung.stunden", an: 12, wertAn: 12, wertAus: 0, symbol: "system_update_alt", de: "Nach Updates sehen", en: "Check for updates", hde: "Fragt regelmäßig die Paketquellen und GitHub nach neuen Versionen. Aus: nur von Hand.", hen: "Regularly asks the package mirrors and GitHub for new versions. Off: only by hand.", ziel: "aktualisierung/aktualisierung.stunden" },
        { w: "laden.bewertungen", an: true, symbol: "star", de: "Sterne im Laden", en: "Store ratings", hde: "Kennung des geöffneten Programms an odrs.gnome.org.", hen: "ID of the opened program to odrs.gnome.org.", ziel: "programme/laden.bewertungen" },
        { w: "assistent.websuche", an: true, symbol: "travel_explore", de: "Websuche des Assistenten", en: "Assistant web search", hde: "Nur wenn du fragst und ein Anbieter gewählt ist.", hen: "Only when you ask and a provider is chosen.", ziel: "assistent/assistent.websuche" }
    ]
    Repeater {
        model: wurzel.dienste
        Zeile {
            id: z
            required property var modelData
            // Schalter oder Zahl: wertAus heißt aus, alles andere an (z. B. Update-Abstand in Stunden).
            readonly property bool ein: modelData.wertAus !== undefined ? Einstellungen.wert(modelData.w, modelData.an) !== modelData.wertAus : Einstellungen.wert(modelData.w, modelData.an) === true
            symbol: modelData.symbol
            an: ein
            titel: Sprache.t(modelData.de, modelData.en)
            zeile: Sprache.t(modelData.hde, modelData.hen)
            Knopf {
                flach: true
                text: Sprache.t("Mehr", "More")
                onGedrueckt: Flaechen.oeffne("einstellungen", z.modelData.ziel)
            }
            Schalter {
                an: z.ein
                name: z.titel
                onUmgeschaltet: neu => Einstellungen.setze(z.modelData.w, z.modelData.wertAus === undefined ? neu : neu ? z.modelData.wertAn : z.modelData.wertAus)
            }
        }
    }
}
