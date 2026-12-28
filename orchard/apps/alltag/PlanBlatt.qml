import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "gesundheit.js" as G

// Neuer Trainingsplan: Vorlage wählen, Tage je Woche, Stufe, Dauer, Start – mit Vorschau, bevor er angelegt wird.
Blatt {
    id: wurzel

    property var vorlagen: []
    property string vorlage: ""
    property int tage: 3
    property string stufe: "einstieg"
    property int wochen: 8
    property var vorschau: null
    readonly property var gewaehlt: vorlagen.find(v => v.id === vorlage) ?? null
    breite: 600
    titel: Sprache.t("Neuer Trainingsplan", "New training plan")

    function zeige(liste) {
        vorlagen = liste;
        waehle(liste.length ? liste[0] : null);
        startFeld.text = "";
        startFeld.falsch = false;
        auf();
    }
    function waehle(v) {
        if (!v)
            return;
        vorlage = v.id;
        tage = v.tage;
        stufe = v.stufe;
        wochen = v.wochen;
        rechne();
    }
    function rechne() {
        const start = Alltag.leseDatum(startFeld.text);
        startFeld.falsch = start === null;
        if (start === null || !gewaehlt)
            return;
        Alltag.hole("alltag", "sport_vorschlag", { vorlage: vorlage, tage: tage, stufe: stufe, wochen: wochen, start: start }, o => wurzel.vorschau = o);
    }
    function anlegen() {
        const start = Alltag.leseDatum(startFeld.text);
        if (start === null || !gewaehlt) {
            startFeld.falsch = true;
            return;
        }
        Alltag.tue("alltag", "sport_plan_neu", { vorlage: vorlage, tage: tage, stufe: stufe, wochen: wochen, start: start }, () => {
            Alltag.melde(Sprache.t("Plan „%1“ angelegt", "Plan “%1” created").arg(wurzel.gewaehlt.name), true);
            wurzel.zu();
        });
    }

    Schrift {
        width: parent.width
        text: Sprache.t("Ziel", "Goal")
        leise: true
        groesse: Optik.klein
    }
    Grid {
        id: raster
        width: parent.width
        columns: width > 480 ? 2 : 1
        spacing: 8
        Repeater {
            model: wurzel.vorlagen
            WahlKarte {
                required property var modelData
                width: (raster.width - raster.spacing * (raster.columns - 1)) / raster.columns
                symbol: G.art(modelData.ziel === "kraft" ? "kraft" : modelData.ziel === "rad" ? "rad" : modelData.ziel === "fit" ? "hiit" : "laufen")[0]
                titel: modelData.name
                text: modelData.text
                gewaehlt: wurzel.vorlage === modelData.id
                onGedrueckt: wurzel.waehle(modelData)
            }
        }
    }
    Schrift {
        width: parent.width
        text: Sprache.t("Tage je Woche", "Days per week")
        leise: true
        groesse: Optik.klein
    }
    Segmente {
        werte: [["2", "2", "2"], ["3", "3", "3"], ["4", "4", "4"], ["5", "5", "5"], ["6", "6", "6"]]
        wert: String(wurzel.tage)
        onGewaehlt: id => {
            wurzel.tage = Number(id);
            wurzel.rechne();
        }
    }
    Schrift {
        width: parent.width
        text: Sprache.t("Stufe", "Level")
        leise: true
        groesse: Optik.klein
    }
    Segmente {
        werte: [["einstieg", "Einstieg", "Beginner", "eco"], ["mittel", "Mittel", "Intermediate", "trending_up"], ["erfahren", "Erfahren", "Advanced", "bolt"]]
        wert: wurzel.stufe
        onGewaehlt: id => {
            wurzel.stufe = id;
            wurzel.rechne();
        }
    }
    Row {
        width: parent.width
        spacing: 12
        Column {
            spacing: 5
            Schrift {
                text: Sprache.t("Wochen", "Weeks")
                leise: true
                groesse: Optik.klein
            }
            Segmente {
                werte: [["4", "4", "4"], ["6", "6", "6"], ["8", "8", "8"], ["10", "10", "10"], ["12", "12", "12"], ["16", "16", "16"]]
                wert: String(wurzel.wochen)
                onGewaehlt: id => {
                    wurzel.wochen = Number(id);
                    wurzel.rechne();
                }
            }
        }
        Feld {
            id: startFeld
            width: Math.max(140, parent.width - x)
            titel: Sprache.t("Beginn (leer: diese Woche)", "Start (empty: this week)")
            hinweis: Sprache.t("z. B. 4.1.", "e.g. 2027-01-04")
            eingabe.onTextChanged: wurzel.rechne()
        }
    }
    Rectangle {
        visible: wurzel.vorschau !== null
        width: parent.width
        height: vorschauText.implicitHeight + 24
        radius: 12
        color: Qt.alpha("#13a07f", 0.1)
        Schrift {
            id: vorschauText
            x: 12
            y: 12
            width: parent.width - 24
            wrapMode: Text.Wrap
            readonly property var p: wurzel.vorschau ? wurzel.vorschau.plan : null
            readonly property int ersteWoche: p ? p.einheiten.filter(e => e.woche === 1).reduce((s, e) => s + e.dauer, 0) : 0
            readonly property int letzteWoche: p ? p.einheiten.filter(e => e.woche === p.wochen - 1).reduce((s, e) => s + e.dauer, 0) : 0
            text: p ? Sprache.t("%1 Wochen ab %2 · %3 Einheiten · erste Woche %4, später bis %5 je Woche", "%1 weeks from %2 · %3 sessions · first week %4, later up to %5 per week").arg(p.wochen).arg(Alltag.datumKurz(p.start)).arg(p.einheiten.length).arg(G.dauer(ersteWoche)).arg(G.dauer(Math.max(ersteWoche, letzteWoche))) + "\n" + wurzel.vorschau.hinweis : ""
            groesse: Optik.klein + 1
        }
    }
    knoepfe: [
        Knopf {
            text: Sprache.t("Abbrechen", "Cancel")
            onGedrueckt: wurzel.zu()
        },
        Knopf {
            text: Sprache.t("Plan anlegen", "Create plan")
            symbol: "add"
            aktiv: true
            onGedrueckt: wurzel.anlegen()
        }
    ]
}
