import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam
import "gesundheit.js" as G
import "sport.js" as S

// Sport: „Woche“ (aktiver Plan, nächste Einheit, Ziele, Minuten je Woche), „Pläne“ (Vorlagen, Einheiten je Woche) und
// „Trainings“ (alle Trainings aus allen Quellen, doppelte nur einmal; ein Klick zeigt Strecke und Kennzahlen).
Seite {
    id: wurzel

    property string ansicht: "woche"
    property var liste: []
    property bool geladen: false
    property var sport: ({ plaene: [], ziele: [], vorlagen: [], naechste: null })
    property string planWahl: ""
    property string filter: ""
    readonly property int zielTraining: Einstellungen.wert("alltag.zielTraining", 150)
    readonly property string heute: Alltag.iso(new Date())
    readonly property var aktiv: sport.plaene.find(p => p.aktiv) ?? null
    readonly property var gezeigt: sport.plaene.find(p => p.id === planWahl) ?? aktiv ?? (sport.plaene.length ? sport.plaene[sport.plaene.length - 1] : null)
    readonly property var dieseWoche: S.woche(aktiv, heute)
    readonly property bool einplanbar: aktiv !== null && dieseWoche.some(t => t.datum >= heute && t.einheiten.some(e => !e.eingeplant && e.stand !== "erledigt"))
    readonly property var gefiltert: filter === "" ? liste : liste.filter(t => t.art === filter)
    readonly property var arten: [...new Set(liste.map(t => t.art))]
    readonly property var wochen: G.wochen(gefiltert, heute, breite > 700 ? 16 : 10)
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
        Alltag.hole("alltag", "sport", {}, o => wurzel.sport = o);
    }
    function monatName(m) {
        return new Date(Number(m.slice(0, 4)), Number(m.slice(5, 7)) - 1, 1).toLocaleDateString(Qt.locale(Sprache.deutsch ? "de_DE" : "en_GB"), "MMMM yyyy");
    }
    function km(m) {
        return m >= 1000 ? Alltag.zahl(m / 1000, m < 10000 ? 2 : 1) + " km" : Alltag.zahl(m) + " m";
    }
    function zielText(z) {
        const art = z.sportart ? Sprache.t(G.art(z.sportart)[1], G.art(z.sportart)[2]) + " · " : "";
        if (z.art === "termin")
            return z.tageBis > 0 ? Sprache.t("noch %1 Tage", "%1 days to go").arg(z.tageBis) : z.tageBis === 0 ? Sprache.t("heute!", "today!") : Sprache.t("vorbei", "over");
        if (z.art === "kmMonat")
            return art + Sprache.t("%1 von %2 km in diesem Monat", "%1 of %2 km this month").arg(Alltag.zahl(z.ist ?? 0, 1)).arg(Alltag.zahl(z.wert));
        if (z.art === "einheitenWoche")
            return art + Sprache.t("%1 von %2 Einheiten in dieser Woche", "%1 of %2 sessions this week").arg(z.ist ?? 0).arg(z.wert);
        return art + Sprache.t("%1 von %2 Minuten in dieser Woche", "%1 of %2 minutes this week").arg(z.ist ?? 0).arg(z.wert);
    }
    function zielName(z) {
        return z.titel || (z.art === "kmMonat" ? Sprache.t("Kilometer im Monat", "Kilometres per month") : z.art === "einheitenWoche" ? Sprache.t("Einheiten je Woche", "Sessions per week") : z.art === "minutenWoche" ? Sprache.t("Minuten je Woche", "Minutes per week") : Sprache.t("Termin", "Event"));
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

    aktionen: [
        Segmente {
            anchors.verticalCenter: parent.verticalCenter
            werte: [["woche", "Woche", "Week", "calendar_view_week"], ["plaene", "Pläne", "Plans", "event_note"], ["trainings", "Trainings", "Workouts", "directions_run"]]
            wert: wurzel.ansicht
            knapp: wurzel.width < 640
            onGewaehlt: id => wurzel.ansicht = id
        },
        Knopf {
            anchors.verticalCenter: parent.verticalCenter
            symbol: "add"
            text: wurzel.width < 760 ? "" : Sprache.t("Plan", "Plan")
            onGedrueckt: planBlatt.zeige(wurzel.sport.vorlagen)
            Accessible.name: Sprache.t("Neuer Trainingsplan", "New training plan")
        }
    ]
    blaetter: [
        PlanBlatt {
            id: planBlatt
        },
        ZielBlatt {
            id: zielBlatt
        },
        TrainingBlatt {
            id: detail
        }
    ]

    // ───── Woche ─────
    Leer {
        visible: wurzel.ansicht === "woche" && wurzel.aktiv === null
        Layout.fillWidth: true
        Layout.topMargin: 24
        symbol: "event_note"
        titel: Sprache.t("Noch kein Trainingsplan", "No training plan yet")
        text: Sprache.t("Wähle ein Ziel – 5 km, Halbmarathon, Kraft oder einfach fit bleiben. Die Einheiten landen auf Wunsch im Tagesplan, Trainings von Strava oder aus Exporten haken sie von selbst ab.", "Pick a goal – 5 km, half marathon, strength or just staying fit. Sessions can go into your day plan, and workouts from Strava or exports tick them off by themselves.")
        knopf: Sprache.t("Plan wählen", "Choose plan")
        knopfSymbol: "add"
        onGedrueckt: planBlatt.zeige(wurzel.sport.vorlagen)
    }
    Kachel {
        visible: wurzel.ansicht === "woche" && wurzel.aktiv !== null
        symbol: "event_note"
        ton: "#13a07f"
        titel: wurzel.aktiv ? wurzel.aktiv.name : ""
        verweis: Sprache.t("Plan", "Plan")
        onVerweisGewaehlt: wurzel.ansicht = "plaene"
        Schrift {
            Layout.fillWidth: true
            text: wurzel.aktiv ? (wurzel.aktiv.woche > 0 ? Sprache.t("Woche %1 von %2", "Week %1 of %2").arg(wurzel.aktiv.woche).arg(wurzel.aktiv.wochen) : Sprache.t("Beginnt am %1", "Starts on %1").arg(Alltag.datumKurz(wurzel.aktiv.start))) + "  ·  " + Sprache.t("%1 von %2 Einheiten geschafft", "%1 of %2 sessions done").arg(wurzel.aktiv.erledigt).arg(wurzel.aktiv.gesamt) : ""
            leise: true
            groesse: Optik.klein + 1
        }
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 6
            radius: 3
            color: Optik.erhoben
            Rectangle {
                width: parent.width * (wurzel.aktiv && wurzel.aktiv.gesamt ? wurzel.aktiv.erledigt / wurzel.aktiv.gesamt : 0)
                height: parent.height
                radius: 3
                color: "#13a07f"
                Behavior on width {
                    NumberAnimation {
                        duration: Bewegung.oeffnen
                        easing.type: Easing.OutCubic
                    }
                }
            }
        }
        // Die sieben Tage: Punkt je Einheit, gefärbt nach Stand
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 6
            spacing: 6
            Repeater {
                model: wurzel.dieseWoche
                Rectangle {
                    id: tagZelle
                    required property var modelData
                    readonly property bool istHeute: modelData.datum === wurzel.heute
                    Layout.fillWidth: true
                    Layout.preferredHeight: 64
                    radius: 12
                    color: istHeute ? Qt.alpha(Optik.akzent, 0.12) : Optik.erhoben
                    border.width: istHeute ? 1 : 0
                    border.color: Qt.alpha(Optik.akzent, 0.5)
                    Column {
                        anchors.centerIn: parent
                        spacing: 4
                        Schrift {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: S.tagKurz(tagZelle.modelData.tag, Sprache.deutsch) + " " + Number(tagZelle.modelData.datum.slice(8, 10))
                            groesse: Optik.klein
                            leise: !tagZelle.istHeute
                            font.weight: tagZelle.istHeute ? Font.DemiBold : Font.Normal
                        }
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            spacing: 3
                            height: 22
                            Repeater {
                                model: tagZelle.modelData.einheiten
                                Rectangle {
                                    required property var modelData
                                    width: 22
                                    height: 22
                                    radius: 11
                                    color: modelData.stand === "erledigt" ? "#13a07f" : "transparent"
                                    border.width: modelData.stand === "erledigt" ? 0 : 1.5
                                    border.color: modelData.stand === "verpasst" ? Qt.alpha(Optik.warnung, 0.7) : modelData.stand === "heute" ? Optik.akzent : Optik.linie
                                    Symbol {
                                        anchors.centerIn: parent
                                        name: modelData.stand === "erledigt" ? "check" : G.art(modelData.art)[0]
                                        groesse: 13
                                        color: modelData.stand === "erledigt" ? "white" : modelData.stand === "heute" ? Optik.akzent : Optik.leise
                                    }
                                }
                            }
                            Rectangle {
                                visible: tagZelle.modelData.einheiten.length === 0
                                anchors.verticalCenter: parent.verticalCenter
                                width: 5
                                height: 5
                                radius: 3
                                color: Optik.linie
                                Accessible.name: Sprache.t("Ruhetag", "Rest day")
                            }
                        }
                    }
                }
            }
        }
        Repeater {
            model: wurzel.dieseWoche.reduce((alle, t) => alle.concat(t.einheiten), [])
            EinheitZeile {
                required property var modelData
                e: modelData
                onTrainingGewaehlt: id => detail.zeige(id)
            }
        }
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 4
            spacing: 8
            Knopf {
                visible: wurzel.einplanbar
                symbol: "view_timeline"
                text: Sprache.t("Woche in den Tagesplan", "Put week into day plan")
                onGedrueckt: Alltag.tue("alltag", "sport_einplanen", { plan: wurzel.aktiv.id }, o => Alltag.melde(o.neu === 1 ? Sprache.t("1 Einheit im Tagesplan – der Kalender erinnert dich", "1 session in the day plan – the calendar will remind you") : Sprache.t("%1 Einheiten im Tagesplan – der Kalender erinnert dich", "%1 sessions in the day plan – the calendar will remind you").arg(o.neu), true))
            }
            Item {
                Layout.fillWidth: true
            }
            Schrift {
                text: Sprache.t("Ein passendes Training am selben Tag hakt die Einheit ab.", "A matching workout on the same day ticks the session off.")
                leise: true
                groesse: Optik.klein - 1
                visible: wurzel.breite > 720
            }
        }
    }
    Kachel {
        visible: wurzel.ansicht === "woche"
        symbol: "flag"
        ton: "#f59e0b"
        titel: Sprache.t("Ziele", "Goals")
        verweis: Sprache.t("Neues Ziel", "New goal")
        onVerweisGewaehlt: zielBlatt.zeige(null)
        Schrift {
            visible: wurzel.sport.ziele.length === 0
            Layout.fillWidth: true
            text: Sprache.t("Noch keine Ziele. Zum Beispiel: 50 km im Monat laufen, 3 Einheiten je Woche oder ein Stadtlauf mit Datum.", "No goals yet. For example: run 50 km a month, 3 sessions a week or a city run with a date.")
            leise: true
            groesse: Optik.klein
            wrapMode: Text.Wrap
        }
        Repeater {
            model: wurzel.sport.ziele
            Item {
                id: zielZeile
                required property var modelData
                readonly property real anteil: S.zielAnteil(modelData)
                Layout.fillWidth: true
                implicitHeight: 46
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: zielBlatt.zeige(zielZeile.modelData)
                }
                Schrift {
                    y: 4
                    width: parent.width * 0.5
                    text: wurzel.zielName(zielZeile.modelData)
                    font.weight: Font.DemiBold
                    elide: Text.ElideRight
                }
                Schrift {
                    y: 4
                    anchors.right: parent.right
                    width: parent.width * 0.5
                    horizontalAlignment: Text.AlignRight
                    text: wurzel.zielText(zielZeile.modelData)
                    leise: true
                    groesse: Optik.klein
                    elide: Text.ElideLeft
                }
                Rectangle {
                    visible: zielZeile.anteil >= 0
                    y: 30
                    width: parent.width
                    height: 6
                    radius: 3
                    color: Optik.erhoben
                    Rectangle {
                        width: parent.width * Math.max(0, zielZeile.anteil)
                        height: parent.height
                        radius: 3
                        color: zielZeile.anteil >= 1 ? "#13a07f" : "#f59e0b"
                    }
                }
            }
        }
    }

    // ───── Pläne ─────
    Leer {
        visible: wurzel.ansicht === "plaene" && wurzel.sport.plaene.length === 0
        Layout.fillWidth: true
        Layout.topMargin: 24
        symbol: "event_note"
        titel: Sprache.t("Noch kein Trainingsplan", "No training plan yet")
        text: Sprache.t("Pläne entstehen aus Vorlagen und passen sich an Tage je Woche und Stufe an.", "Plans come from templates and adapt to days per week and level.")
        knopf: Sprache.t("Plan wählen", "Choose plan")
        knopfSymbol: "add"
        onGedrueckt: planBlatt.zeige(wurzel.sport.vorlagen)
    }
    Flow {
        visible: wurzel.ansicht === "plaene" && wurzel.sport.plaene.length > 1
        Layout.fillWidth: true
        spacing: 6
        Repeater {
            model: wurzel.sport.plaene
            Knopf {
                required property var modelData
                symbol: modelData.aktiv ? "radio_button_checked" : "event_note"
                text: modelData.name
                aktiv: wurzel.gezeigt !== null && wurzel.gezeigt.id === modelData.id
                onGedrueckt: wurzel.planWahl = modelData.id
            }
        }
    }
    Kachel {
        visible: wurzel.ansicht === "plaene" && wurzel.gezeigt !== null
        symbol: "event_note"
        ton: "#13a07f"
        titel: wurzel.gezeigt ? wurzel.gezeigt.name : ""
        RowLayout {
            Layout.fillWidth: true
            spacing: 10
            Schrift {
                Layout.fillWidth: true
                text: wurzel.gezeigt ? Alltag.datumKurz(wurzel.gezeigt.start) + " – " + Alltag.datumKurz(wurzel.gezeigt.ende) + "  ·  " + Sprache.t("%1 von %2 Einheiten · %3 trainiert", "%1 of %2 sessions · %3 trained").arg(wurzel.gezeigt.erledigt).arg(wurzel.gezeigt.gesamt).arg(G.dauer(wurzel.gezeigt.minutenErledigt)) : ""
                leise: true
                groesse: Optik.klein + 1
                wrapMode: Text.Wrap
            }
            Schrift {
                text: Sprache.t("Aktiv", "Active")
                groesse: Optik.klein
            }
            Schalter {
                an: wurzel.gezeigt ? wurzel.gezeigt.aktiv : false
                name: Sprache.t("Plan aktiv", "Plan active")
                onUmgeschaltet: neu => Alltag.tue("alltag", "sport_plan_aendere", { id: wurzel.gezeigt.id, aktiv: neu })
            }
            Knopf {
                symbol: "delete"
                flach: true
                onGedrueckt: loeschFrage.visible = !loeschFrage.visible
                Accessible.name: Sprache.t("Plan löschen", "Delete plan")
            }
        }
        RowLayout {
            id: loeschFrage
            visible: false
            Layout.fillWidth: true
            Schrift {
                Layout.fillWidth: true
                text: Sprache.t("Plan löschen? Trainings bleiben, Zeitblöcke im Kalender auch.", "Delete plan? Workouts stay, and so do time blocks in the calendar.")
                groesse: Optik.klein
                wrapMode: Text.Wrap
            }
            Knopf {
                text: Sprache.t("Löschen", "Delete")
                farbe: Optik.warnung
                onGedrueckt: {
                    loeschFrage.visible = false;
                    Alltag.tue("alltag", "sport_plan_loesche", { id: wurzel.gezeigt.id });
                    wurzel.planWahl = "";
                }
            }
        }
        Repeater {
            model: S.wochen(wurzel.gezeigt)
            ColumnLayout {
                id: wocheBlock
                required property var modelData
                readonly property bool jetzt: modelData.von <= wurzel.heute && wurzel.heute <= modelData.bis
                Layout.fillWidth: true
                spacing: 2
                RowLayout {
                    Layout.fillWidth: true
                    Layout.topMargin: 8
                    Schrift {
                        text: Sprache.t("Woche %1", "Week %1").arg(wocheBlock.modelData.woche)
                        font.weight: Font.DemiBold
                        color: wocheBlock.jetzt ? Optik.akzent : Optik.text
                    }
                    Schrift {
                        Layout.fillWidth: true
                        text: Alltag.datumKurz(wocheBlock.modelData.von) + " – " + Alltag.datumKurz(wocheBlock.modelData.bis) + "  ·  " + G.dauer(wocheBlock.modelData.einheiten.reduce((s, e) => s + e.dauer, 0))
                        leise: true
                        groesse: Optik.klein
                    }
                    Schrift {
                        text: wocheBlock.modelData.erledigt + "/" + wocheBlock.modelData.einheiten.length
                        leise: wocheBlock.modelData.erledigt < wocheBlock.modelData.einheiten.length
                        color: wocheBlock.modelData.erledigt === wocheBlock.modelData.einheiten.length ? "#13a07f" : Optik.leise
                        groesse: Optik.klein
                    }
                }
                Repeater {
                    model: wocheBlock.modelData.einheiten
                    EinheitZeile {
                        required property var modelData
                        e: modelData
                        onTrainingGewaehlt: id => detail.zeige(id)
                    }
                }
            }
        }
    }

    // ───── Trainings ─────
    Leer {
        visible: wurzel.ansicht === "trainings" && wurzel.geladen && wurzel.liste.length === 0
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
        visible: wurzel.ansicht === "trainings" && wurzel.arten.length > 1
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
        visible: (wurzel.ansicht === "trainings" || wurzel.ansicht === "woche") && wurzel.liste.length > 0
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
            visible: wurzel.ansicht === "trainings"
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
                    beruehrt: zeilenMaus.containsMouse
                    MouseArea {
                        id: zeilenMaus
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: detail.zeige(zeile.modelData.id)
                    }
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
                        Symbol {
                            visible: zeile.modelData.strecke
                            name: "route"
                            groesse: 16
                            color: Optik.leise
                            Accessible.name: Sprache.t("mit Strecke", "with route")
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
        visible: wurzel.ansicht === "trainings" && wurzel.gefiltert.length > 200
        Layout.fillWidth: true
        text: Sprache.t("Es werden die letzten 200 Trainings gezeigt.", "Showing the last 200 workouts.")
        leise: true
        groesse: Optik.klein
        horizontalAlignment: Text.AlignHCenter
    }
}
