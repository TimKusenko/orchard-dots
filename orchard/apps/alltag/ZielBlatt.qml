import QtQuick
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam

// Sport-Ziel anlegen oder ändern: km im Monat, Einheiten oder Minuten je Woche, oder ein Termin (Wettkampf) mit Countdown.
Blatt {
    id: wurzel

    property var eintrag: null
    property string art: "kmMonat"
    property string sportart: ""
    breite: 520
    titel: eintrag ? Sprache.t("Ziel bearbeiten", "Edit goal") : Sprache.t("Neues Ziel", "New goal")

    function zeige(x) {
        eintrag = x;
        art = x ? x.art : "kmMonat";
        sportart = x ? (x.sportart ?? "") : "";
        wertFeld.text = x && x.wert ? String(x.wert) : "";
        titelFeld.text = x ? (x.titel ?? "") : "";
        datumFeld.text = x && x.datum ? Alltag.datumKurz(x.datum) : "";
        wertFeld.falsch = titelFeld.falsch = datumFeld.falsch = false;
        auf();
    }
    function sichern() {
        const a = { art: art, sportart: sportart, titel: titelFeld.text.trim() };
        if (eintrag)
            a.id = eintrag.id;
        if (art === "termin") {
            const d = Alltag.leseDatum(datumFeld.text);
            datumFeld.falsch = !d;
            titelFeld.falsch = a.titel === "";
            if (!d || a.titel === "")
                return;
            a.datum = d;
        } else {
            const w = Number(wertFeld.text.replace(",", "."));
            wertFeld.falsch = !(w > 0);
            if (!(w > 0))
                return;
            a.wert = w;
        }
        Alltag.tue("alltag", "sport_ziel", a, () => wurzel.zu());
    }

    Segmente {
        werte: [["kmMonat", "km im Monat", "km per month", "route"], ["einheitenWoche", "Einheiten/Woche", "Sessions/week", "event_repeat"], ["minutenWoche", "Minuten/Woche", "Minutes/week", "timer"], ["termin", "Termin", "Event", "flag"]]
        wert: wurzel.art
        knapp: wurzel.width < 620
        onGewaehlt: id => wurzel.art = id
    }
    Feld {
        id: titelFeld
        width: parent.width
        titel: wurzel.art === "termin" ? Sprache.t("Was?", "What?") : Sprache.t("Name (frei)", "Name (optional)")
        hinweis: wurzel.art === "termin" ? Sprache.t("z. B. Stadtlauf 10 km", "e.g. city run 10 km") : ""
    }
    Feld {
        id: wertFeld
        visible: wurzel.art !== "termin"
        width: parent.width
        titel: wurzel.art === "kmMonat" ? Sprache.t("Kilometer im Monat", "Kilometres per month") : wurzel.art === "einheitenWoche" ? Sprache.t("Einheiten je Woche", "Sessions per week") : Sprache.t("Minuten je Woche", "Minutes per week")
        hinweis: wurzel.art === "kmMonat" ? "50" : wurzel.art === "einheitenWoche" ? "3" : "150"
        onAngenommen: wurzel.sichern()
    }
    Feld {
        id: datumFeld
        visible: wurzel.art === "termin"
        width: parent.width
        titel: Sprache.t("Datum", "Date")
        hinweis: Sprache.t("z. B. 18.4.2027", "e.g. 2027-04-18")
        onAngenommen: wurzel.sichern()
    }
    Schrift {
        visible: wurzel.art !== "termin"
        text: Sprache.t("Welche Sportart zählt?", "Which sport counts?")
        leise: true
        groesse: Optik.klein
    }
    Segmente {
        visible: wurzel.art !== "termin"
        werte: [["", "Alle", "All", "all_inclusive"], ["laufen", "Laufen", "Running", "directions_run"], ["rad", "Rad", "Cycling", "directions_bike"], ["schwimmen", "Schwimmen", "Swimming", "pool"], ["kraft", "Kraft", "Strength", "fitness_center"]]
        wert: wurzel.sportart
        knapp: wurzel.width < 620
        onGewaehlt: id => wurzel.sportart = id
    }
    knoepfe: [
        Knopf {
            visible: wurzel.eintrag !== null
            text: Sprache.t("Löschen", "Delete")
            farbe: Optik.warnung
            onGedrueckt: Alltag.tue("alltag", "sport_ziel", { id: wurzel.eintrag.id, weg: true }, () => wurzel.zu())
        },
        Knopf {
            text: Sprache.t("Abbrechen", "Cancel")
            onGedrueckt: wurzel.zu()
        },
        Knopf {
            text: Sprache.t("Sichern", "Save")
            aktiv: true
            onGedrueckt: wurzel.sichern()
        }
    ]
}
