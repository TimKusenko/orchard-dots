import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

Item {
    id: wurzel

    property var d: null
    property int jahr: 0

    // „+12 % zum Vorjahr (bis Juni)“ – nur mit echten Zahlen aus dem Vorjahr, sonst leer.
    function vergleich() {
        const v = d?.vorjahr;
        if (!v || Einstellungen.wert("geschaeft.vorjahrVergleich", true) !== true)
            return "";
        const bis = d.bis_monat < 12 ? Sprache.t(" (bis %1)", " (to %1)").arg(Sprache.gebiet.standaloneMonthName(d.bis_monat - 1, Locale.ShortFormat)) : "";
        if (v.gewinn_cent <= 0)
            return Sprache.t("Vorjahr: %1", "Last year: %1").arg(Geschaeft.geld(v.gewinn_cent)) + bis;
        const p = Math.round((d.vergleich.gewinn_cent - v.gewinn_cent) / v.gewinn_cent * 100);
        return (p > 0 ? "+" : p < 0 ? "−" : "±") + Math.abs(p) + Sprache.t(" % zum Vorjahr", " % vs. last year") + bis;
    }
    function lade() {
        Geschaeft.hole("ueberblick", jahr > 0 ? { jahr: jahr } : {}, o => {
            wurzel.d = o;
            wurzel.jahr = o.jahr;
        });
    }
    onVisibleChanged: if (visible) {
        lade();
        ladeKennzahlen(false);
    }

    // Kennzahlen aus Dashboards: nur solange der Überblick zu sehen ist, höchstens alle paar Minuten.
    property var kennzahlen: []
    property double _kennZuletzt: 0
    function ladeKennzahlen(sofort) {
        if (!sofort && Date.now() - _kennZuletzt < 30000)
            return;
        _kennZuletzt = Date.now();
        kennruf.rufe(Dashboards.befehl("kennzahlen"), "{}");
    }
    Component.onCompleted: {
        lade();
        Dashboards.lade();
        ladeKennzahlen(true);
    }
    Ruf {
        id: kennruf
        onZeile: o => wurzel.kennzahlen = o.kennzahlen ?? []
    }
    Timer {
        running: wurzel.visible
        repeat: true
        interval: Math.max(1, Einstellungen.wert("geschaeft.dashboardMinuten", 5)) * 60000
        onTriggered: wurzel.ladeKennzahlen(true)
    }
    Connections {
        target: Geschaeft
        function onStandChanged() {
            if (wurzel.visible)
                wurzel.lade();
        }
    }

    Blatt {
        titel: Sprache.t("Überblick", "Overview")
        visible: wurzel.d !== null
        // Der schnelle Weg: was man hier am häufigsten anfängt.
        aktionen: [
            Knopf {
                symbol: "shopping_bag"
                text: Sprache.t("Ausgabe", "Expense")
                onGedrueckt: Geschaeft.neu("ausgaben", 0)
            },
            Knopf {
                symbol: "request_quote"
                text: Sprache.t("Angebot", "Quote")
                onGedrueckt: Geschaeft.neu("angebote", 0)
            },
            Knopf {
                symbol: "add"
                text: Sprache.t("Neue Rechnung", "New invoice")
                aktiv: true
                onGedrueckt: Geschaeft.neu("rechnungen", 0)
            }
        ]

        Repeater {
            model: wurzel.d?.warnungen ?? []
            Zeile {
                required property var modelData
                symbol: "warning"
                ton: Optik.warnung
                titel: Sprache.deutsch ? modelData.de : modelData.en
                knopf: Sprache.t("Ansehen", "View")
                onGewaehlt: modelData.lauf ? Geschaeft.oeffne("lauf", modelData.lauf) : modelData.beleg ? Geschaeft.oeffne("rechnungen", modelData.beleg) : Geschaeft.oeffne("systeme", 0)
            }
        }
        Zeile {
            visible: wurzel.d?.firma_fehlt ?? false
            symbol: "badge"
            titel: Sprache.t("Trage zuerst deine Firmendaten ein", "Enter your company details first")
            text: Sprache.t("Ohne Name, Anschrift und Steuernummer lässt sich keine Rechnung ausstellen.", "No invoice can be issued without name, address and tax number.")
            knopf: Sprache.t("Jetzt eintragen", "Enter now")
            onGewaehlt: Geschaeft.oeffne("firma", 0)
        }

        GridLayout {
            Layout.fillWidth: true
            columns: width > 560 ? 3 : 1
            columnSpacing: 12
            rowSpacing: 12
            uniformCellWidths: true
            Repeater {
                model: wurzel.d ? [[Sprache.t("Offen", "Open"), Geschaeft.geld(wurzel.d.offen_cent), wurzel.d.offen.length === 1 ? Sprache.t("1 Rechnung", "1 invoice") : Sprache.t("%1 Rechnungen", "%1 invoices").arg(wurzel.d.offen.length), Optik.text],
                    [Sprache.t("Überfällig", "Overdue"), Geschaeft.geld(wurzel.d.ueberfaellig_cent), wurzel.d.ueberfaellig === 1 ? Sprache.t("1 Rechnung", "1 invoice") : Sprache.t("%1 Rechnungen", "%1 invoices").arg(wurzel.d.ueberfaellig), wurzel.d.ueberfaellig > 0 ? Optik.warnung : Optik.text],
                    [Sprache.t("Gewinn %1", "Profit %1").arg(wurzel.d.jahr), Geschaeft.geld(wurzel.d.summe.gewinn_cent), wurzel.vergleich() || Sprache.t("vor Steuern", "before tax"), wurzel.d.summe.gewinn_cent < 0 ? Optik.warnung : Optik.text]] : []
                Karte {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: 86
                    Column {
                        x: 16
                        y: 13
                        width: parent.width - 32
                        spacing: 3
                        Schrift {
                            width: parent.width
                            text: modelData[0]
                            stufe: "klein"
                        }
                        Schrift {
                            width: parent.width
                            text: modelData[1]
                            color: modelData[3]
                            stufe: "titel"
                            font.features: ({ tnum: 1 })
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: Optik.gross
                        }
                        Schrift {
                            width: parent.width
                            text: modelData[2]
                            stufe: "klein"
                        }
                    }
                }
            }
        }

        // Heute: was jetzt dran ist. Nur wenn es etwas gibt.
        Abschnitt {
            id: heuteBlock
            readonly property bool an: Einstellungen.wert("geschaeft.heuteImUeberblick", true) === true
            readonly property var auf: wurzel.d?.aufgaben ?? []
            visible: an && (auf.length > 0 || (wurzel.d?.laeuft ?? null) !== null || (wurzel.d?.mahnbar ?? 0) > 0 || (wurzel.d?.zeit_offen_minuten ?? 0) > 0)
            titel: Sprache.t("Heute", "Today")
            Zeile {
                visible: (wurzel.d?.laeuft ?? null) !== null
                symbol: "timer"
                ton: Optik.akzent
                titel: Sprache.t("Stoppuhr läuft: %1", "Timer running: %1").arg(wurzel.d?.laeuft?.kunde ?? "")
                text: [wurzel.d?.laeuft?.text ?? "", Sprache.t("seit %1", "for %1").arg(Geschaeft.dauer(wurzel.d?.laeuft?.bisher_minuten ?? 0))].filter(t => t !== "").join(" · ")
                knopf: Sprache.t("Ansehen", "View")
                onGewaehlt: Geschaeft.oeffne("arbeit", 0)
            }
            Zeile {
                visible: (wurzel.d?.mahnbar ?? 0) > 0
                symbol: "notification_important"
                ton: Optik.warnung
                titel: (wurzel.d?.mahnbar ?? 0) === 1 ? Sprache.t("1 Rechnung kannst du jetzt mahnen", "1 invoice is ready for a reminder") : Sprache.t("%1 Rechnungen kannst du jetzt mahnen", "%1 invoices are ready for a reminder").arg(wurzel.d?.mahnbar ?? 0)
                text: Sprache.t("Die Zahlungsfrist ist abgelaufen.", "The payment deadline has passed.")
                knopf: Sprache.t("Ansehen", "View")
                onGewaehlt: {
                    const r = (wurzel.d?.offen ?? []).find(x => x.mahnen?.jetzt);
                    Geschaeft.oeffne("rechnungen", (wurzel.d?.mahnbar ?? 0) === 1 && r ? r.id : 0);
                }
            }
            Repeater {
                model: heuteBlock.auf.slice(0, 5)
                AufgabeZeile {
                    required property var modelData
                    aufgabe: modelData
                    heute: wurzel.d?.heute ?? ""
                }
            }
            Zeile {
                visible: (wurzel.d?.zeit_offen_minuten ?? 0) > 0
                symbol: "schedule"
                titel: Sprache.t("%1 noch nicht abgerechnet", "%1 not billed yet").arg(Geschaeft.dauer(wurzel.d?.zeit_offen_minuten ?? 0))
                knopf: Sprache.t("Abrechnen", "Bill")
                onGewaehlt: Geschaeft.oeffne("arbeit", 0)
            }
            Schrift {
                Layout.fillWidth: true
                visible: (wurzel.d?.aufgaben_offen ?? 0) > heuteBlock.auf.length
                text: Sprache.t("%1 weitere Aufgaben ohne nahes Datum", "%1 more tasks without a close date").arg((wurzel.d?.aufgaben_offen ?? 0) - heuteBlock.auf.length)
                stufe: "klein"
                TapHandler {
                    onTapped: Geschaeft.oeffne("arbeit", 0)
                }
            }
        }

        // Kennzahlen aus angebundenen Dashboards (Finanz-Programme, Statusseiten, Grafana)
        GridLayout {
            Layout.fillWidth: true
            visible: wurzel.kennzahlen.length > 0
            columns: width > 560 ? 3 : 1
            columnSpacing: 12
            rowSpacing: 12
            uniformCellWidths: true
            Repeater {
                model: wurzel.kennzahlen
                Karte {
                    id: kennkarte
                    required property var modelData
                    readonly property var k: modelData
                    readonly property bool warnt: !k.ok || (k.runter ?? 0) > 0 || (k.alarme ?? 0) > 0
                    Layout.fillWidth: true
                    implicitHeight: 92
                    beruehrt: kennmaus.containsMouse
                    Accessible.role: Accessible.Button
                    Accessible.name: k.name
                    MouseArea {
                        id: kennmaus
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: Geschaeft.oeffne("dashboards", 0)
                    }
                    Column {
                        x: 16
                        y: 13
                        width: parent.width - 32
                        spacing: 3
                        Row {
                            width: parent.width
                            spacing: 6
                            Symbol {
                                name: Dashboards.symbol(kennkarte.k.art)
                                groesse: 15
                                color: Optik.leise
                            }
                            Schrift {
                                width: parent.width - 21
                                text: kennkarte.k.name
                                stufe: "klein"
                            }
                        }
                        Schrift {
                            width: parent.width
                            text: !kennkarte.k.ok ? Sprache.t("Nicht erreichbar", "Not reachable") : kennkarte.k.art === "finanz" ? Dashboards.zahl(kennkarte.k.wert, kennkarte.k.einheit) : kennkarte.k.art === "uptime" ? kennkarte.k.hoch + " / " + kennkarte.k.monitore.length : kennkarte.k.alarme === null || kennkarte.k.alarme === undefined ? String(kennkarte.k.panels?.length ?? 0) : String(kennkarte.k.alarme)
                            color: kennkarte.warnt ? Optik.warnung : Optik.text
                            stufe: "titel"
                            font.features: ({ tnum: 1 })
                            fontSizeMode: Text.HorizontalFit
                            minimumPixelSize: Optik.gross
                        }
                        Schrift {
                            width: parent.width
                            text: !kennkarte.k.ok ? (Sprache.deutsch ? kennkarte.k.fehler : kennkarte.k.error) : kennkarte.k.art === "finanz" ? (kennkarte.k.anzahl !== undefined ? (kennkarte.k.anzahl === 1 ? Sprache.t("1 Rechnung", "1 invoice") : Sprache.t("%1 Rechnungen", "%1 invoices").arg(kennkarte.k.anzahl)) : Dashboards.kennzahlName(Dashboards.liste.find(d => d.id === kennkarte.k.id) ?? {})) : kennkarte.k.art === "uptime" ? ((kennkarte.k.runter ?? 0) > 0 ? Sprache.t("%1 gestört", "%1 down").arg(kennkarte.k.runter) : Sprache.t("alle erreichbar", "all up")) : kennkarte.k.alarme === null || kennkarte.k.alarme === undefined ? Sprache.t("Kennzahlen", "Figures") : Sprache.t("Alarme aktiv", "Alerts firing")
                            stufe: "klein"
                        }
                    }
                }
            }
        }

        // Ganz am Anfang: statt einer leeren Seite die drei ersten Schritte.
        ColumnLayout {
            readonly property bool leer: wurzel.d !== null && (wurzel.d.summe?.einnahmen_cent ?? 0) === 0 && (wurzel.d.summe?.ausgaben_cent ?? 0) === 0 && (wurzel.d.offen ?? []).length === 0 && (wurzel.d.entwuerfe ?? 0) === 0 && (wurzel.d.jahre ?? []).length <= 1
            visible: leer
            Layout.fillWidth: true
            Layout.topMargin: 6
            spacing: 6
            Schrift {
                text: Sprache.t("So geht es los", "Getting started")
                stufe: "ueberschrift"
            }
            Zeile {
                symbol: "person_add"
                titel: Sprache.t("1. Kunden anlegen", "1. Add a customer")
                text: Sprache.t("Name und Anschrift genügen, der Rest geht später.", "Name and address are enough, the rest can wait.")
                knopf: Sprache.t("Anlegen", "Add")
                onGewaehlt: Geschaeft.neu("kunden", 0)
            }
            Zeile {
                symbol: "receipt_long"
                titel: Sprache.t("2. Erste Rechnung schreiben", "2. Write the first invoice")
                text: Sprache.t("Als Entwurf speichern, prüfen, ausstellen – dann gibt es das PDF.", "Save as a draft, check, issue – then there is the PDF.")
                knopf: Sprache.t("Schreiben", "Write")
                onGewaehlt: Geschaeft.neu("rechnungen", 0)
            }
            Zeile {
                symbol: "shopping_bag"
                titel: Sprache.t("3. Ausgaben mit Beleg erfassen", "3. Record expenses with receipts")
                text: Sprache.t("Dann rechnet der Überblick Gewinn und Vorsteuer je Monat.", "Then the overview works out profit and input tax per month.")
                knopf: Sprache.t("Erfassen", "Record")
                onGewaehlt: Geschaeft.neu("ausgaben", 0)
            }
        }

        // Einnahmen und Ausgaben je Monat, mit Hilfslinien und dem laufenden Monat hervorgehoben.
        Karte {
            id: jahreskarte
            readonly property var monate: wurzel.d?.monate ?? []
            readonly property real hoechst: monate.reduce((h, m) => Math.max(h, m.einnahmen_cent, m.ausgaben_cent), 0)
            // Runde Schritte (1, 2 oder 5 × 10ⁿ €), damit die Hilfslinien glatte Beträge zeigen.
            readonly property real schritt: {
                if (hoechst <= 0)
                    return 1;
                const roh = hoechst / 3, p = Math.pow(10, Math.floor(Math.log10(roh)));
                return [1, 2, 5, 10].map(f => f * p).find(x => x >= roh);
            }
            readonly property real oben: Math.max(1, Math.ceil(hoechst / schritt) * schritt)
            readonly property int jetztMonat: wurzel.jahr === new Date().getFullYear() ? new Date().getMonth() : -1
            property int zeiger: -1
            readonly property var gezeigt: zeiger >= 0 && monate.length > 0 ? monate[zeiger] : wurzel.d?.summe
            function kurz(c) {
                return (c / 100).toLocaleString(Qt.locale("de_DE"), "f", 0) + " €";
            }
            Layout.fillWidth: true
            implicitHeight: 286
            // Ohne Zahlen bleibt die leere Grafik weg: Der Überblick soll ruhig sein, nicht voller Nullen.
            visible: hoechst > 0 || (wurzel.d?.jahre ?? []).length > 1

            RowLayout {
                id: jahrzeile
                x: 16
                y: 10
                width: parent.width - 26
                Schrift {
                    Layout.fillWidth: true
                    text: jahreskarte.zeiger >= 0 ? Sprache.gebiet.standaloneMonthName(jahreskarte.zeiger) + " " + wurzel.jahr : Sprache.t("Jahr %1", "Year %1").arg(wurzel.jahr)
                    stufe: "ueberschrift"
                }
                Knopf {
                    symbol: "chevron_left"
                    flach: true
                    enabled: (wurzel.d?.jahre ?? []).some(j => j < wurzel.jahr)
                    Accessible.name: Sprache.t("Früheres Jahr", "Earlier year")
                    onGedrueckt: {
                        wurzel.jahr = wurzel.d.jahre.filter(j => j < wurzel.jahr).pop();
                        wurzel.lade();
                    }
                }
                Knopf {
                    symbol: "chevron_right"
                    flach: true
                    enabled: (wurzel.d?.jahre ?? []).some(j => j > wurzel.jahr)
                    Accessible.name: Sprache.t("Späteres Jahr", "Later year")
                    onGedrueckt: {
                        wurzel.jahr = wurzel.d.jahre.find(j => j > wurzel.jahr);
                        wurzel.lade();
                    }
                }
            }
            Flow {
                id: legende
                x: 16
                anchors.top: jahrzeile.bottom
                anchors.topMargin: 2
                width: parent.width - 32
                spacing: 18
                Repeater {
                    model: jahreskarte.gezeigt ? [[Optik.akzent, Sprache.t("Einnahmen", "Income"), jahreskarte.gezeigt.einnahmen_cent], [Optik.leise, Sprache.t("Ausgaben", "Expenses"), jahreskarte.gezeigt.ausgaben_cent], ["transparent", Sprache.t("Gewinn", "Profit"), jahreskarte.gezeigt.gewinn_cent]] : []
                    Row {
                        required property var modelData
                        spacing: 6
                        Rectangle {
                            visible: parent.modelData[0] !== "transparent"
                            anchors.verticalCenter: parent.verticalCenter
                            width: 10
                            height: 10
                            radius: 3
                            color: parent.modelData[0]
                        }
                        Schrift {
                            text: parent.modelData[1]
                            stufe: "klein"
                        }
                        Schrift {
                            text: Geschaeft.geld(parent.modelData[2])
                            stufe: "klein"
                            leise: false
                            color: parent.modelData[0] === "transparent" && parent.modelData[2] < 0 ? Optik.warnung : Optik.text
                            font.features: ({ tnum: 1 })
                        }
                    }
                }
            }
            // Hilfslinien mit Beträgen links
            Repeater {
                model: jahreskarte.hoechst > 0 ? Math.round(jahreskarte.oben / jahreskarte.schritt) : 0
                Item {
                    required property int index
                    readonly property real wert: (index + 1) * jahreskarte.schritt
                    x: 16
                    y: balken.y + balken.height - Math.round(balken.height * wert / jahreskarte.oben)
                    width: jahreskarte.width - 32
                    Rectangle {
                        x: 58
                        width: parent.width - 58
                        height: 1
                        color: Optik.linie
                        opacity: 0.55
                    }
                    Schrift {
                        width: 52
                        y: -height / 2
                        text: jahreskarte.kurz(parent.wert)
                        stufe: "klein"
                        horizontalAlignment: Text.AlignRight
                        font.features: ({ tnum: 1 })
                    }
                }
            }
            Row {
                id: balken
                x: 16 + 58
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 34
                width: parent.width - 32 - 58
                height: 150
                Repeater {
                    model: jahreskarte.monate
                    Item {
                        id: monat
                        required property var modelData
                        required property int index
                        width: balken.width / 12
                        height: balken.height
                        Accessible.role: Accessible.StaticText
                        Accessible.name: Sprache.gebiet.standaloneMonthName(index) + ": " + Geschaeft.geld(modelData.einnahmen_cent) + ", " + Geschaeft.geld(modelData.ausgaben_cent)
                        Rectangle {
                            anchors.fill: parent
                            anchors.bottomMargin: -22
                            radius: 8
                            color: Optik.beruehrt
                            visible: jahreskarte.zeiger === monat.index
                        }
                        Row {
                            anchors.horizontalCenter: parent.horizontalCenter
                            height: parent.height
                            spacing: 2
                            Repeater {
                                model: [[monat.modelData.einnahmen_cent, Optik.akzent], [monat.modelData.ausgaben_cent, Optik.leise]]
                                Rectangle {
                                    required property var modelData
                                    anchors.bottom: parent.bottom
                                    width: Math.min(16, (monat.width - 8) / 2)
                                    height: jahreskarte.hoechst > 0 ? Math.max(modelData[0] > 0 ? 2 : 0, Math.round(monat.height * modelData[0] / jahreskarte.oben)) : 0
                                    topLeftRadius: 4
                                    topRightRadius: 4
                                    color: modelData[1]
                                    opacity: jahreskarte.zeiger < 0 || jahreskarte.zeiger === monat.index ? 1 : 0.45
                                }
                            }
                        }
                        Schrift {
                            anchors.top: parent.bottom
                            anchors.topMargin: 4
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: monat.width > 34 ? Sprache.gebiet.standaloneMonthName(monat.index, Locale.ShortFormat).slice(0, 3) : monat.index + 1
                            stufe: "klein"
                            leise: monat.index !== jahreskarte.jetztMonat
                            color: monat.index === jahreskarte.jetztMonat ? Optik.akzent : Optik.leise
                            font.weight: monat.index === jahreskarte.jetztMonat ? Font.DemiBold : Font.Normal
                        }
                        HoverHandler {
                            onHoveredChanged: if (hovered)
                                jahreskarte.zeiger = monat.index
                            else if (jahreskarte.zeiger === monat.index)
                                jahreskarte.zeiger = -1
                        }
                    }
                }
            }
            Rectangle {
                x: balken.x
                anchors.bottom: balken.bottom
                anchors.bottomMargin: -1
                width: balken.width
                height: 1
                color: Optik.linie
            }
            Schrift {
                anchors.centerIn: balken
                visible: jahreskarte.hoechst === 0
                text: Sprache.t("Noch keine Zahlungen oder Ausgaben", "No payments or expenses yet")
                leise: true
            }
        }
        Schrift {
            Layout.fillWidth: true
            visible: jahreskarte.visible
            text: (wurzel.d?.kleinunternehmer ? Sprache.t("Nach Zahlungsdatum.", "By payment date.") : Sprache.t("Nach Zahlungsdatum, ohne Umsatzsteuer. Im Jahr %1: %2 Umsatzsteuer eingenommen, %3 Vorsteuer bezahlt.", "By payment date, without VAT. In %1: %2 VAT received, %3 input tax paid.").arg(wurzel.jahr).arg(Geschaeft.geld(wurzel.d?.summe.ust_cent ?? 0)).arg(Geschaeft.geld(wurzel.d?.summe.vorsteuer_cent ?? 0))) + " " + Sprache.t("Ersetzt keine Steuerberatung.", "Not a substitute for tax advice.")
            wrapMode: Text.Wrap
            stufe: "klein"
        }

        Abschnitt {
            visible: (wurzel.d?.offen.length ?? 0) > 0
            titel: Sprache.t("Offene Rechnungen", "Open invoices")
            Repeater {
                model: (wurzel.d?.offen ?? []).slice(0, 8)
                Zeile {
                    required property var modelData
                    titel: modelData.kunde
                    text: modelData.nummer + " · " + Sprache.t("fällig am ", "due ") + Geschaeft.tag(modelData.faellig_am)
                    zustand: modelData.zustand
                    wert: Geschaeft.geld(modelData.offen_cent)
                    onGewaehlt: Geschaeft.oeffne("rechnungen", modelData.id)
                }
            }
        }
        Abschnitt {
            visible: (wurzel.d?.wartungen.length ?? 0) > 0
            titel: Sprache.t("Anstehende Wartungen", "Upcoming maintenance")
            Repeater {
                model: wurzel.d?.wartungen ?? []
                Zeile {
                    required property var modelData
                    symbol: "build"
                    titel: modelData.name
                    text: modelData.kunde ?? ""
                    wert: modelData.faellig ? Sprache.t("Jetzt fällig", "Due now") : Geschaeft.tag(modelData.faellig_am)
                    onGewaehlt: Geschaeft.oeffne("systeme", modelData.id)
                }
            }
        }
        Zeile {
            visible: (wurzel.d?.entwuerfe ?? 0) > 0
            symbol: "edit_note"
            titel: (wurzel.d?.entwuerfe ?? 0) === 1 ? Sprache.t("1 Entwurf wartet", "1 draft is waiting") : Sprache.t("%1 Entwürfe warten", "%1 drafts are waiting").arg(wurzel.d?.entwuerfe ?? 0)
            onGewaehlt: Geschaeft.oeffne("rechnungen", 0)
        }
    }
}
