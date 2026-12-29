import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Zeit und Aufgaben: Stoppuhr je Kunde, offene Zeiten als Rechnungsentwurf, Aufgaben zum Abhaken.
Item {
    id: wurzel

    property var zd: null // Antwort von „zeiten“
    property var aufgaben: []
    property var kunden: []
    property bool erledigte: false
    property int kunde: 0 // Vorauswahl für die Stoppuhr
    property string form: "" // "", "neu" oder Nummer der Zeit als Text
    property var bearbeitet: null
    property int abrechnen: 0 // Kunde, dessen Stundensatz gerade gefragt wird
    property double takt: Date.now()
    readonly property var laeuft: zd?.laeuft ?? null
    readonly property string heute: Qt.formatDate(new Date(), "yyyy-MM-dd")

    function zeige(id) {
        lade();
    }
    function neu(k) {
        kunde = k;
        lade();
    }
    function lade() {
        Geschaeft.hole("zeiten", {}, o => wurzel.zd = o);
        Geschaeft.hole("aufgaben", { erledigte: erledigte }, o => wurzel.aufgaben = o.aufgaben);
        Geschaeft.hole("kunden", {}, o => wurzel.kunden = o.kunden.map(k => ({ id: k.id, name: k.name })));
    }
    // Sekunden seit dem Start; aus der Uhr gerechnet, nicht hochgezählt.
    function sekunden() {
        if (!laeuft)
            return 0;
        const b = new Date(laeuft.beginn);
        return Math.max(0, Math.floor((takt - b.getTime()) / 1000));
    }
    function uhr(s) {
        return Math.floor(s / 3600) + ":" + String(Math.floor(s / 60) % 60).padStart(2, "0") + ":" + String(s % 60).padStart(2, "0");
    }
    onVisibleChanged: if (visible) {
        takt = Date.now();
        lade();
    }
    onErledigteChanged: lade()
    Component.onCompleted: lade()
    Connections {
        target: Geschaeft
        function onStandChanged() {
            if (wurzel.visible)
                wurzel.lade();
        }
    }
    // Nur solange die Seite zu sehen ist und die Stoppuhr läuft.
    Timer {
        running: wurzel.visible && wurzel.laeuft !== null && Qt.application.state === Qt.ApplicationActive
        interval: 1000
        repeat: true
        onTriggered: wurzel.takt = Date.now()
    }

    Blatt {
        titel: Sprache.t("Zeit & Aufgaben", "Time & tasks")

        // ── Stoppuhr ──
        Abschnitt {
            titel: Sprache.t("Stoppuhr", "Timer")
            RowLayout {
                Layout.fillWidth: true
                visible: wurzel.laeuft !== null
                spacing: 16
                Rectangle {
                    implicitWidth: 12
                    implicitHeight: 12
                    radius: 6
                    color: Optik.warnung
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2
                    Schrift {
                        text: wurzel.uhr(wurzel.sekunden())
                        stufe: "grosstitel"
                        font.features: ({ tnum: 1 })
                    }
                    Schrift {
                        Layout.fillWidth: true
                        text: [wurzel.laeuft?.kunde ?? "", wurzel.laeuft?.text ?? ""].filter(t => t !== "").join(" · ")
                        stufe: "klein"
                    }
                }
                Knopf {
                    symbol: "stop"
                    text: Sprache.t("Anhalten", "Stop")
                    aktiv: true
                    enabled: !Geschaeft.schreibt
                    onGedrueckt: Geschaeft.tue("zeit-stopp", {}, o => Geschaeft.melde(Sprache.t("%1 gespeichert.", "%1 saved.").arg(Geschaeft.dauer(o.minuten)), true))
                }
            }
            RowLayout {
                Layout.fillWidth: true
                visible: wurzel.laeuft === null
                spacing: 12
                Auswahl {
                    id: startKunde
                    Layout.maximumWidth: 260
                    titel: Sprache.t("Kunde", "Customer")
                    hinweis: Sprache.t("Kunde wählen", "Choose customer")
                    werte: wurzel.kunden
                    wahl: wurzel.kunde
                    onGeaendert: n => wurzel.kunde = n
                }
                Feld {
                    id: startText
                    titel: Sprache.t("Tätigkeit (freiwillig)", "Activity (optional)")
                    hinweis: Sprache.t("z. B. Startseite gestalten", "e.g. designing the home page")
                    onAngenommen: startKnopf.gedrueckt()
                }
                Knopf {
                    id: startKnopf
                    Layout.alignment: Qt.AlignBottom
                    symbol: "play_arrow"
                    text: Sprache.t("Starten", "Start")
                    aktiv: true
                    enabled: !Geschaeft.schreibt && wurzel.kunde > 0
                    onGedrueckt: if (enabled)
                        Geschaeft.tue("zeit-start", { kunde_id: wurzel.kunde, text: startText.text }, () => {
                            startText.text = "";
                            wurzel.takt = Date.now();
                        })
                }
            }
            Schrift {
                Layout.fillWidth: true
                visible: wurzel.laeuft === null && wurzel.kunden.length === 0
                text: Sprache.t("Lege zuerst einen Kunden an, dann kannst du Zeit für ihn erfassen.", "Add a customer first, then you can track time for them.")
                stufe: "klein"
                wrapMode: Text.Wrap
            }
        }

        // ── Offene Zeiten je Kunde ──
        Abschnitt {
            visible: (wurzel.zd?.offen ?? []).length > 0
            titel: Sprache.t("Noch nicht abgerechnet", "Not billed yet")
            Repeater {
                model: wurzel.zd?.offen ?? []
                ColumnLayout {
                    id: oz
                    required property var modelData
                    Layout.fillWidth: true
                    spacing: 8
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 8
                        Zeile {
                            initialen: Geschaeft.initialen(oz.modelData.kunde)
                            titel: oz.modelData.kunde
                            text: oz.modelData.anzahl === 1 ? Sprache.t("1 Eintrag", "1 entry") : Sprache.t("%1 Einträge", "%1 entries").arg(oz.modelData.anzahl)
                            wert: Geschaeft.dauer(oz.modelData.minuten)
                            onGewaehlt: Geschaeft.oeffne("kunden", oz.modelData.kunde_id)
                        }
                        Knopf {
                            symbol: "receipt_long"
                            text: Sprache.t("Abrechnen", "Bill")
                            onGedrueckt: wurzel.abrechnen = wurzel.abrechnen === oz.modelData.kunde_id ? 0 : oz.modelData.kunde_id
                        }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        visible: wurzel.abrechnen === oz.modelData.kunde_id
                        spacing: 12
                        onVisibleChanged: if (visible)
                            satz.fokus()
                        Feld {
                            id: satz
                            Layout.maximumWidth: 200
                            titel: Sprache.t("Stundensatz in €", "Hourly rate in €")
                            rechts: true
                            text: Einstellungen.wert("geschaeft.stundensatz", 0) > 0 ? Geschaeft.feldbetrag(Einstellungen.wert("geschaeft.stundensatz", 0) * 100) : ""
                            onAngenommen: anlegen.gedrueckt()
                        }
                        Schrift {
                            Layout.fillWidth: true
                            Layout.alignment: Qt.AlignBottom
                            Layout.bottomMargin: 9
                            text: Sprache.t("Je Eintrag eine Position, aufgerundet auf %1 min.", "One item per entry, rounded up to %1 min.").arg(Einstellungen.wert("geschaeft.zeitTakt", 15))
                            stufe: "klein"
                        }
                        Knopf {
                            id: anlegen
                            Layout.alignment: Qt.AlignBottom
                            text: Sprache.t("Rechnungsentwurf anlegen", "Create draft invoice")
                            aktiv: true
                            enabled: !Geschaeft.schreibt && satz.text.trim() !== ""
                            onGedrueckt: if (enabled)
                                Geschaeft.tue("zeiten-abrechnen", { kunde_id: oz.modelData.kunde_id, stundensatz: satz.text, takt: Einstellungen.wert("geschaeft.zeitTakt", 15) }, o => {
                                    wurzel.abrechnen = 0;
                                    Geschaeft.oeffne("rechnungen", o.id);
                                })
                        }
                    }
                }
            }
        }

        // ── Erfasste Zeiten ──
        Abschnitt {
            titel: Sprache.t("Erfasste Zeiten", "Recorded time")
            Flow {
                Layout.fillWidth: true
                visible: wurzel.form === ""
                spacing: 8
                Knopf {
                    symbol: "more_time"
                    text: Sprache.t("Zeit nachtragen", "Add time")
                    enabled: wurzel.kunden.length > 0
                    onGedrueckt: {
                        wurzel.bearbeitet = null;
                        wurzel.form = "neu";
                    }
                }
            }
            Loader {
                Layout.fillWidth: true
                active: wurzel.form !== ""
                visible: active
                sourceComponent: ColumnLayout {
                    id: fb
                    readonly property var e: wurzel.bearbeitet ?? ({})
                    spacing: 10
                    RowLayout {
                        spacing: 12
                        Auswahl {
                            id: fKunde
                            titel: Sprache.t("Kunde", "Customer")
                            hinweis: Sprache.t("Kunde wählen", "Choose customer")
                            werte: wurzel.kunden
                            wahl: fb.e.kunde_id ?? wurzel.kunde
                        }
                        Datumsfeld {
                            id: fTag
                            Layout.maximumWidth: 150
                            leerErlaubt: false
                            titel: Sprache.t("Datum", "Date")
                            text: fb.e.beginn ? Geschaeft.tag(fb.e.beginn.slice(0, 10)) : Geschaeft.heute()
                        }
                        Feld {
                            id: fDauer
                            Layout.maximumWidth: 130
                            titel: Sprache.t("Dauer", "Duration")
                            hinweis: "1:30"
                            text: fb.e.minuten ? Geschaeft.dauer(fb.e.minuten).split(" ")[0] : ""
                        }
                    }
                    Feld {
                        id: fText
                        titel: Sprache.t("Tätigkeit", "Activity")
                        text: fb.e.text ?? ""
                    }
                    Row {
                        spacing: 8
                        Knopf {
                            text: Sprache.t("Speichern", "Save")
                            aktiv: true
                            enabled: !Geschaeft.schreibt && fKunde.wahl > 0 && fDauer.text.trim() !== ""
                            onGedrueckt: Geschaeft.tue("zeit-speichern", { zeit: { id: wurzel.bearbeitet?.id ?? null, kunde_id: fKunde.wahl, datum: fTag.text, dauer: fDauer.text, text: fText.text } }, () => wurzel.form = "")
                        }
                        Knopf {
                            text: Sprache.t("Abbrechen", "Cancel")
                            onGedrueckt: wurzel.form = ""
                        }
                        Knopf {
                            visible: wurzel.bearbeitet !== null
                            symbol: "delete"
                            Accessible.name: Sprache.t("Löschen", "Delete")
                            onGedrueckt: Geschaeft.tue("zeit-loeschen", { id: wurzel.bearbeitet.id }, () => wurzel.form = "")
                        }
                    }
                }
            }
            Repeater {
                model: (wurzel.zd?.zeiten ?? []).slice(0, 40)
                Zeile {
                    required property var modelData
                    implicitHeight: 46
                    titel: [Geschaeft.tag(modelData.beginn.slice(0, 10)), modelData.text || Sprache.t("Arbeitszeit", "Work time")].join(" · ")
                    text: modelData.kunde
                    wert: Geschaeft.dauer(modelData.minuten)
                    onGewaehlt: {
                        wurzel.bearbeitet = modelData;
                        wurzel.form = "";
                        wurzel.form = String(modelData.id);
                    }
                }
            }
            Schrift {
                Layout.fillWidth: true
                visible: (wurzel.zd?.zeiten ?? []).length === 0 && wurzel.form === ""
                text: Sprache.t("Noch keine offenen Zeiten. Starte die Stoppuhr oder trage Zeit nach; abgerechnete Zeiten stehen in der Rechnung.", "No unbilled time yet. Start the timer or add time; billed time is listed on the invoice.")
                stufe: "klein"
                wrapMode: Text.Wrap
            }
        }

        // ── Aufgaben ──
        Abschnitt {
            titel: Sprache.t("Aufgaben", "Tasks")
            RowLayout {
                Layout.fillWidth: true
                spacing: 12
                Feld {
                    id: neueAufgabe
                    titel: Sprache.t("Neue Aufgabe", "New task")
                    hinweis: Sprache.t("z. B. Texte für die Startseite anfragen", "e.g. ask for home page texts")
                    onAngenommen: dazu.gedrueckt()
                }
                Auswahl {
                    id: aufKunde
                    Layout.maximumWidth: 200
                    titel: Sprache.t("Kunde", "Customer")
                    hinweis: Sprache.t("Ohne Kunde", "No customer")
                    werte: [{ id: 0, name: Sprache.t("Ohne Kunde", "No customer") }].concat(wurzel.kunden)
                }
                Datumsfeld {
                    id: aufBis
                    Layout.maximumWidth: 150
                    titel: Sprache.t("Fällig am", "Due on")
                }
                Knopf {
                    id: dazu
                    Layout.alignment: Qt.AlignBottom
                    symbol: "add"
                    Accessible.name: Sprache.t("Aufgabe hinzufügen", "Add task")
                    aktiv: true
                    enabled: !Geschaeft.schreibt && neueAufgabe.text.trim() !== ""
                    onGedrueckt: if (enabled)
                        Geschaeft.tue("aufgabe-speichern", { aufgabe: { text: neueAufgabe.text, kunde_id: aufKunde.wahl || null, faellig: aufBis.text } }, () => {
                            neueAufgabe.text = "";
                            aufBis.text = "";
                            neueAufgabe.fokus();
                        })
                }
            }
            Repeater {
                model: wurzel.aufgaben
                AufgabeZeile {
                    required property var modelData
                    aufgabe: modelData
                    heute: wurzel.heute
                }
            }
            RowLayout {
                Layout.fillWidth: true
                Schrift {
                    Layout.fillWidth: true
                    text: wurzel.aufgaben.length === 0 ? Sprache.t("Nichts zu tun.", "Nothing to do.") : ""
                    stufe: "klein"
                }
                Knopf {
                    flach: true
                    text: wurzel.erledigte ? Sprache.t("Erledigte ausblenden", "Hide done") : Sprache.t("Erledigte zeigen", "Show done")
                    onGedrueckt: wurzel.erledigte = !wurzel.erledigte
                }
            }
        }
    }
}
