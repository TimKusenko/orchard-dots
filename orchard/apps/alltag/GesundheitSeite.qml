import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "gesundheit.js" as G

// Gesundheit: Tageswerte aus den eingelesenen Exporten (Schritte, Schlaf, Puls, Gewicht, Training) mit Zielen.
// Alles kommt aus ~/.local/share/orchard/alltag/gesundheit.db – nichts verlässt den Rechner.
Seite {
    id: wurzel

    property string bereich: "30"
    property var d: null
    readonly property var tage: d?.tage ?? []
    readonly property var heute: tage.length ? tage[tage.length - 1] : ({})
    readonly property var gestern: tage.length > 1 ? tage[tage.length - 2] : ({})
    readonly property int zielSchritte: Einstellungen.wert("alltag.zielSchritte", 8000)
    readonly property real zielSchlaf: Einstellungen.wert("alltag.zielSchlaf", 8) * 60
    readonly property int zielTraining: Einstellungen.wert("alltag.zielTraining", 150)
    readonly property real zielGewicht: Einstellungen.wert("alltag.zielGewicht", 0)
    readonly property int spalten: breite > 900 ? 4 : breite > 620 ? 2 : 1
    readonly property int wocheMinuten: tage.slice(-7).reduce((a, t) => a + (t.training ?? 0), 0)

    function lade() {
        Alltag.hole("alltag", "gesundheit", { tage: Number(bereich) }, o => wurzel.d = o);
    }
    function beschrifte(iso, woche) {
        const t = Alltag.ausIso(iso);
        if (woche)
            return t.toLocaleDateString(Qt.locale(Sprache.deutsch ? "de_DE" : "en_GB"), Sprache.deutsch ? "d. MMM" : "d MMM");
        return Number(bereich) <= 7 ? t.toLocaleDateString(Qt.locale(Sprache.deutsch ? "de_DE" : "en_GB"), "ddd") : t.getDate() + "." + (t.getMonth() + 1) + ".";
    }
    // Schlaf der letzten Nacht steht beim heutigen Tag; fehlt er, der von gestern.
    readonly property var nacht: heute.schlaf !== undefined ? heute.schlaf : gestern.schlaf
    readonly property var gewichte: d ? G.punkte(d.gewichte ?? [], d.von, d.bis).map(p => Object.assign(p, { text: Alltag.datumKurz(p.datum) })) : []

    onBereichChanged: lade()
    onVisibleChanged: if (visible) {
        lade();
        Alltag.stravaAbgleich(true);
    }
    Component.onCompleted: {
        lade();
        Alltag.stravaAbgleich(true);
    }
    Connections {
        target: Alltag
        function onStandChanged() {
            if (wurzel.visible)
                wurzel.lade();
        }
    }

    aktionen: [
        Segmente {
            werte: [["7", "Woche", "Week", "calendar_view_week"], ["30", "Monat", "Month", "calendar_view_month"], ["90", "Quartal", "Quarter", "date_range"], ["365", "Jahr", "Year", "calendar_today"]]
            wert: wurzel.bereich
            knapp: wurzel.breite < 640
            onGewaehlt: id => wurzel.bereich = id
        }
    ]

    Leer {
        visible: wurzel.d !== null && !wurzel.d.da
        Layout.fillWidth: true
        Layout.topMargin: 40
        symbol: "monitor_heart"
        titel: Sprache.t("Noch keine Gesundheitsdaten", "No health data yet")
        text: Sprache.t("Lies einen Export deiner Uhr oder deines Handys ein – Health-App, Health Connect, Google Fit, Huawei Health oder Gadgetbridge. Die Daten bleiben auf diesem Rechner.",
                        "Import an export from your watch or phone – Health app, Health Connect, Google Fit, Huawei Health or Gadgetbridge. The data stays on this computer.")
        knopf: Sprache.t("Daten einlesen …", "Import data …")
        knopfSymbol: "download"
        onGedrueckt: Alltag.oeffne("quellen")
    }

    // Kennzahlen
    GridLayout {
        visible: wurzel.d?.da ?? false
        Layout.fillWidth: true
        columns: wurzel.spalten
        columnSpacing: 14
        rowSpacing: 14

        Kennzahl {
            symbol: "footprint"
            ton: "#f08a24"
            titel: Sprache.t("Schritte heute", "Steps today")
            wert: wurzel.heute.schritte !== undefined ? Alltag.zahl(wurzel.heute.schritte) : "–"
            text: Sprache.t("Ziel %1", "Goal %1").arg(Alltag.zahl(wurzel.zielSchritte))
            anteil: (wurzel.heute.schritte ?? 0) / Math.max(1, wurzel.zielSchritte)
        }
        Kennzahl {
            symbol: "bedtime"
            ton: "#6b6bd6"
            titel: Sprache.t("Schlaf letzte Nacht", "Sleep last night")
            wert: wurzel.nacht !== undefined ? G.dauer(wurzel.nacht) : "–"
            text: Sprache.t("Ziel %1", "Goal %1").arg(G.dauer(wurzel.zielSchlaf))
            anteil: (wurzel.nacht ?? 0) / Math.max(1, wurzel.zielSchlaf)
        }
        Kennzahl {
            symbol: "exercise"
            ton: "#13a07f"
            titel: Sprache.t("Training, 7 Tage", "Workouts, 7 days")
            wert: G.dauer(wurzel.wocheMinuten)
            text: Sprache.t("Ziel %1 je Woche", "Goal %1 per week").arg(G.dauer(wurzel.zielTraining))
            anteil: wurzel.wocheMinuten / Math.max(1, wurzel.zielTraining)
        }
        Kennzahl {
            readonly property var r: G.mittel(wurzel.tage.slice(-7), "ruhepuls")
            symbol: "favorite"
            ton: "#e0465e"
            titel: Sprache.t("Ruhepuls, 7 Tage", "Resting HR, 7 days")
            wert: r !== null ? Alltag.zahl(r) + " /min" : "–"
            text: {
                const v = G.mittel(wurzel.tage.slice(-37, -7), "ruhepuls");
                if (r === null || v === null)
                    return Sprache.t("Mittel über die Tage mit Messung", "Average over days with data");
                const u = Math.round(r - v);
                return u === 0 ? Sprache.t("wie in den Wochen davor", "same as the weeks before") : Sprache.t("%1 gegenüber den Wochen davor", "%1 vs. the weeks before").arg((u > 0 ? "+" : "−") + Math.abs(u));
            }
            anteil: -1
        }
    }

    Kachel {
        visible: wurzel.d?.da ?? false
        symbol: "footprint"
        ton: "#f08a24"
        titel: Sprache.t("Schritte", "Steps")
        Schrift {
            readonly property var ziele: G.zielTage(wurzel.tage, "schritte", wurzel.zielSchritte)
            readonly property int folge: G.serie(wurzel.tage, "schritte", wurzel.zielSchritte)
            Layout.fillWidth: true
            text: ziele.gemessen === 0 ? Sprache.t("Keine Schritte in diesem Zeitraum.", "No steps in this period.") : Sprache.t("Ziel an %1 von %2 Tagen erreicht · im Mittel %3", "Goal reached on %1 of %2 days · average %3").arg(ziele.erreicht).arg(ziele.gemessen).arg(Alltag.zahl(G.mittel(wurzel.tage, "schritte"))) + (folge > 1 ? Sprache.t(" · %1 Tage in Folge", " · %1 days in a row").arg(folge) : "")
            leise: true
            groesse: Optik.klein + 1
            wrapMode: Text.Wrap
        }
        Balken {
            Layout.fillWidth: true
            werte: G.saeulen(wurzel.tage, "schritte", wurzel.beschrifte)
            ziel: wurzel.zielSchritte
            farbe: "#f08a24"
        }
    }

    GridLayout {
        visible: wurzel.d?.da ?? false
        Layout.fillWidth: true
        columns: wurzel.breite > 820 ? 2 : 1
        columnSpacing: 14
        rowSpacing: 14

        Kachel {
            symbol: "bedtime"
            ton: "#6b6bd6"
            titel: Sprache.t("Schlaf", "Sleep")
            Schrift {
                readonly property var m: G.mittel(wurzel.tage, "schlaf")
                Layout.fillWidth: true
                text: m === null ? Sprache.t("Keine Schlafdaten in diesem Zeitraum.", "No sleep data in this period.") : Sprache.t("Im Mittel %1 je Nacht", "Average %1 per night").arg(G.dauer(m))
                leise: true
                groesse: Optik.klein + 1
            }
            Balken {
                Layout.fillWidth: true
                implicitHeight: 140
                werte: G.saeulen(wurzel.tage, "schlaf", wurzel.beschrifte)
                ziel: wurzel.zielSchlaf
                farbe: "#6b6bd6"
                zeige: w => G.dauer(w)
            }
        }
        Kachel {
            symbol: "fitness_center"
            ton: "#13a07f"
            titel: Sprache.t("Training je Tag", "Workout per day")
            verweis: Sprache.t("Alle", "All")
            onVerweisGewaehlt: Alltag.oeffne("training")
            Schrift {
                Layout.fillWidth: true
                text: wurzel.d?.letztesTraining ? Sprache.t("Zuletzt: %1, %2", "Last: %1, %2").arg(Sprache.t(G.art(wurzel.d.letztesTraining.art)[1], G.art(wurzel.d.letztesTraining.art)[2])).arg(Alltag.tagName(wurzel.d.letztesTraining.beginn.slice(0, 10))) : Sprache.t("Noch kein Training eingelesen.", "No workouts imported yet.")
                leise: true
                groesse: Optik.klein + 1
            }
            Balken {
                Layout.fillWidth: true
                implicitHeight: 140
                werte: G.saeulen(wurzel.tage.map(t => Object.assign({}, t, { training: t.training || null })), "training", wurzel.beschrifte)
                farbe: "#13a07f"
                zeige: w => G.dauer(w)
            }
        }
        Kachel {
            id: pulsKachel
            symbol: "favorite"
            ton: "#e0465e"
            titel: Sprache.t("Puls", "Heart rate")
            readonly property var ruhe: wurzel.tage.map((t, i) => ({ x: wurzel.tage.length > 1 ? i / (wurzel.tage.length - 1) : 0.5, wert: t.ruhepuls, text: Alltag.datumKurz(t.datum) })).filter(p => p.wert !== undefined)
            readonly property var mittel: wurzel.tage.map((t, i) => ({ x: wurzel.tage.length > 1 ? i / (wurzel.tage.length - 1) : 0.5, wert: t.puls, text: Alltag.datumKurz(t.datum) })).filter(p => p.wert !== undefined)
            Schrift {
                Layout.fillWidth: true
                text: pulsKachel.ruhe.length ? Sprache.t("Ruhepuls je Tag", "Resting heart rate per day") : pulsKachel.mittel.length ? Sprache.t("Mittlerer Puls je Tag (kein Ruhepuls im Export)", "Average heart rate per day (no resting rate in the export)") : Sprache.t("Keine Pulsdaten in diesem Zeitraum.", "No heart rate data in this period.")
                leise: true
                groesse: Optik.klein + 1
            }
            Verlauf {
                Layout.fillWidth: true
                punkte: pulsKachel.ruhe.length ? pulsKachel.ruhe : pulsKachel.mittel
                farbe: "#e0465e"
                zeige: w => Alltag.zahl(w) + " /min"
            }
        }
        Kachel {
            symbol: "monitor_weight"
            ton: "#2f8fd8"
            titel: Sprache.t("Gewicht", "Weight")
            Schrift {
                readonly property var p: wurzel.gewichte
                Layout.fillWidth: true
                text: p.length === 0 ? Sprache.t("Kein Gewicht in diesem Zeitraum.", "No weight in this period.") : (Alltag.zahl(p[p.length - 1].wert, 1) + " kg" + (p.length > 1 ? Sprache.t(" · %1 kg seit %2", " · %1 kg since %2").arg((p[p.length - 1].wert - p[0].wert >= 0 ? "+" : "−") + Alltag.zahl(Math.abs(p[p.length - 1].wert - p[0].wert), 1)).arg(p[0].text) : "") + (wurzel.zielGewicht > 0 ? Sprache.t(" · Ziel %1 kg", " · goal %1 kg").arg(Alltag.zahl(wurzel.zielGewicht, 1)) : ""))
                leise: true
                groesse: Optik.klein + 1
                wrapMode: Text.Wrap
            }
            Verlauf {
                Layout.fillWidth: true
                punkte: wurzel.gewichte
                ziel: wurzel.zielGewicht
                farbe: "#2f8fd8"
                zeige: w => Alltag.zahl(w, 1) + " kg"
            }
        }
    }

    Schrift {
        visible: wurzel.d?.da ?? false
        Layout.fillWidth: true
        Layout.topMargin: 4
        text: Sprache.t("Werte von Handy und Uhr werden nicht addiert: je Tag zählt die Quelle mit dem höchsten Wert. Keine medizinische Auswertung.",
                        "Values from phone and watch are not added up: each day counts the source with the highest value. Not a medical assessment.")
        leise: true
        groesse: Optik.klein
        wrapMode: Text.Wrap
    }
}
