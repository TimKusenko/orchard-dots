import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "gesundheit.js" as G

// Training: Minuten je Woche gegen das Wochenziel, darunter alle Trainings aus allen Quellen (doppelte nur einmal).
Seite {
    id: wurzel

    property var liste: []
    property bool geladen: false
    property string filter: ""
    readonly property int zielTraining: Einstellungen.wert("alltag.zielTraining", 150)
    readonly property var gefiltert: filter === "" ? liste : liste.filter(t => t.art === filter)
    readonly property var arten: [...new Set(liste.map(t => t.art))]
    readonly property var wochen: G.wochen(gefiltert, Alltag.iso(new Date()), breite > 700 ? 16 : 10)
    // Monate als Gruppen
    readonly property var gruppen: {
        const aus = [];
        for (const t of gefiltert.slice(0, 200)) {
            const m = t.beginn.slice(0, 7);
            if (!aus.length || aus[aus.length - 1].monat !== m)
                aus.push({ monat: m, eintraege: [] });
            aus[aus.length - 1].eintraege.push(t);
        }
        return aus;
    }

    function lade() {
        Alltag.hole("alltag", "trainings", { anzahl: 1000 }, o => {
            wurzel.liste = o.trainings ?? [];
            wurzel.geladen = true;
        });
    }
    function monatName(m) {
        return new Date(Number(m.slice(0, 4)), Number(m.slice(5, 7)) - 1, 1).toLocaleDateString(Qt.locale(Sprache.deutsch ? "de_DE" : "en_GB"), "MMMM yyyy");
    }
    function km(m) {
        return m >= 1000 ? Alltag.zahl(m / 1000, m < 10000 ? 2 : 1) + " km" : Alltag.zahl(m) + " m";
    }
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

    Leer {
        visible: wurzel.geladen && wurzel.liste.length === 0
        Layout.fillWidth: true
        Layout.topMargin: 40
        symbol: "directions_run"
        titel: Sprache.t("Noch keine Trainings", "No workouts yet")
        text: Sprache.t("Trainings kommen aus den eingelesenen Exporten oder von Strava.", "Workouts come from imported exports or from Strava.")
        knopf: Sprache.t("Quellen öffnen", "Open sources")
        knopfSymbol: "download"
        onGedrueckt: Alltag.oeffne("quellen")
    }

    Flow {
        visible: wurzel.arten.length > 1
        Layout.fillWidth: true
        spacing: 6
        Knopf {
            text: Sprache.t("Alle", "All")
            aktiv: wurzel.filter === ""
            onGedrueckt: wurzel.filter = ""
        }
        Repeater {
            model: wurzel.arten
            Knopf {
                required property string modelData
                symbol: G.art(modelData)[0]
                text: Sprache.t(G.art(modelData)[1], G.art(modelData)[2])
                aktiv: wurzel.filter === modelData
                onGedrueckt: wurzel.filter = wurzel.filter === modelData ? "" : modelData
            }
        }
    }

    Kachel {
        visible: wurzel.liste.length > 0
        symbol: "calendar_view_week"
        ton: "#13a07f"
        titel: Sprache.t("Minuten je Woche", "Minutes per week")
        Schrift {
            readonly property int diese: wurzel.wochen.length ? wurzel.wochen[wurzel.wochen.length - 1].minuten : 0
            readonly property int erreicht: wurzel.wochen.slice(0, -1).filter(w => w.minuten >= wurzel.zielTraining).length
            Layout.fillWidth: true
            text: Sprache.t("Diese Woche %1 von %2 · Ziel in %3 der letzten %4 Wochen erreicht", "This week %1 of %2 · goal reached in %3 of the last %4 weeks").arg(G.dauer(diese)).arg(G.dauer(wurzel.zielTraining)).arg(erreicht).arg(wurzel.wochen.length - 1)
            leise: true
            groesse: Optik.klein + 1
            wrapMode: Text.Wrap
        }
        Balken {
            Layout.fillWidth: true
            werte: wurzel.wochen.map(w => ({ wert: w.minuten, text: Alltag.ausIso(w.woche).getDate() + "." + (Alltag.ausIso(w.woche).getMonth() + 1) + "." }))
            ziel: wurzel.filter === "" ? wurzel.zielTraining : 0
            farbe: "#13a07f"
            zeige: w => G.dauer(w)
        }
    }

    Repeater {
        model: wurzel.gruppen
        ColumnLayout {
            id: gruppe
            required property var modelData
            Layout.fillWidth: true
            spacing: 6
            Schrift {
                Layout.topMargin: 8
                text: wurzel.monatName(gruppe.modelData.monat) + "  ·  " + (gruppe.modelData.eintraege.length === 1 ? Sprache.t("1 Training", "1 workout") : Sprache.t("%1 Trainings", "%1 workouts").arg(gruppe.modelData.eintraege.length))
                font.weight: Font.DemiBold
                leise: true
            }
            Repeater {
                model: gruppe.modelData.eintraege
                Karte {
                    id: zeile
                    required property var modelData
                    readonly property var a: G.art(modelData.art)
                    Layout.fillWidth: true
                    implicitHeight: 62
                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 14
                        anchors.rightMargin: 16
                        spacing: 12
                        Rectangle {
                            Layout.preferredWidth: 36
                            Layout.preferredHeight: 36
                            radius: 18
                            color: Qt.alpha("#13a07f", 0.15)
                            Symbol {
                                anchors.centerIn: parent
                                name: zeile.a[0]
                                groesse: 20
                                color: "#13a07f"
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Schrift {
                                Layout.fillWidth: true
                                text: zeile.modelData.titel || Sprache.t(zeile.a[1], zeile.a[2])
                                font.weight: Font.DemiBold
                                elide: Text.ElideRight
                            }
                            Schrift {
                                Layout.fillWidth: true
                                text: Alltag.tagName(zeile.modelData.beginn.slice(0, 10)) + ", " + zeile.modelData.beginn.slice(11, 16) + "  ·  " + zeile.modelData.quelleName
                                leise: true
                                groesse: Optik.klein
                                elide: Text.ElideRight
                            }
                        }
                        Repeater {
                            model: [[G.dauer(zeile.modelData.dauer / 60), Sprache.t("Dauer", "Time")], [zeile.modelData.distanz ? wurzel.km(zeile.modelData.distanz) : "", Sprache.t("Strecke", "Distance")], [["laufen", "gehen", "wandern"].includes(zeile.modelData.art) ? G.tempo(zeile.modelData.dauer, zeile.modelData.distanz) : "", Sprache.t("Tempo", "Pace")], [zeile.modelData.puls ? zeile.modelData.puls + " /min" : "", Sprache.t("Puls", "Heart rate")], [zeile.modelData.energie ? Alltag.zahl(zeile.modelData.energie) + " kcal" : "", Sprache.t("Energie", "Energy")]].filter(x => x[0] !== "").slice(0, wurzel.breite > 760 ? 5 : 2)
                            ColumnLayout {
                                required property var modelData
                                spacing: 0
                                Layout.preferredWidth: 84
                                Schrift {
                                    Layout.alignment: Qt.AlignRight
                                    text: modelData[0]
                                    font.weight: Font.DemiBold
                                }
                                Schrift {
                                    Layout.alignment: Qt.AlignRight
                                    text: modelData[1]
                                    leise: true
                                    groesse: Optik.klein - 1
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    Schrift {
        visible: wurzel.gefiltert.length > 200
        Layout.fillWidth: true
        text: Sprache.t("Es werden die letzten 200 Trainings gezeigt.", "Showing the last 200 workouts.")
        leise: true
        groesse: Optik.klein
        horizontalAlignment: Text.AlignHCenter
    }
}
