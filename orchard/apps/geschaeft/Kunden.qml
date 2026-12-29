import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

Item {
    id: wurzel

    property string modus: "liste"
    property int nr: 0
    property var kunden: []
    property bool geladen: false
    property var d: null
    property int jahr: new Date().getFullYear()
    // Sortiert nach der gewählten Reihenfolge; Gleichstand nach Name.
    function sortiert(liste, wie) {
        const l = liste.slice();
        if (wie === "umsatz")
            l.sort((a, b) => b.umsatz_jahr_cent - a.umsatz_jahr_cent || a.name.localeCompare(b.name));
        else if (wie === "offen")
            l.sort((a, b) => b.offen_cent - a.offen_cent || b.offen_minuten - a.offen_minuten || a.name.localeCompare(b.name));
        return l;
    }

    function zeige(id) {
        nr = id;
        d = null;
        modus = id > 0 ? "blatt" : "liste";
        lade();
    }
    function neu() {
        nr = 0;
        d = null;
        modus = "form";
    }
    function lade() {
        if (modus === "liste")
            Geschaeft.hole("kunden", {}, o => {
                wurzel.kunden = o.kunden;
                wurzel.jahr = o.jahr ?? wurzel.jahr;
                wurzel.geladen = true;
            });
        else if (modus === "blatt")
            Geschaeft.hole("kunde", { id: nr }, o => wurzel.d = o);
    }
    onVisibleChanged: if (visible)
        lade()
    Component.onCompleted: lade()
    Connections {
        target: Geschaeft
        function onStandChanged() {
            if (wurzel.visible)
                wurzel.lade();
        }
    }

    Liste {
        id: liste
        visible: wurzel.modus === "liste"
        filter: wurzel.kunden.length > 1 ? [["name", "A–Z", "A–Z"], ["umsatz", "Umsatz %1".arg(wurzel.jahr), "Revenue %1".arg(wurzel.jahr)], ["offen", "Offen", "Open"]] : []
        titel: Sprache.t("Kunden", "Customers")
        geladen: wurzel.geladen
        leerSymbol: "group"
        leer: Sprache.t("Noch keine Kunden.", "No customers yet.")
        aktionen: Knopf {
            symbol: "add"
            text: Sprache.t("Neuer Kunde", "New customer")
            aktiv: true
            onGedrueckt: wurzel.neu()
        }
        leerKnopf: Sprache.t("Ersten Kunden anlegen", "Add the first customer")
        onLeerGewaehlt: wurzel.neu()
        model: wurzel.sortiert(wurzel.kunden, liste.wahl)
        unten: wurzel.kunden.length > 0 ? Sprache.t("%1 Kunden · %2 eingenommen in %3", "%1 customers · %2 received in %3").arg(wurzel.kunden.length).arg(Geschaeft.geld(wurzel.kunden.reduce((s, k) => s + k.umsatz_jahr_cent, 0))).arg(wurzel.jahr) : ""
        delegate: Zeile {
            required property var modelData
            width: ListView.view.width
            initialen: Geschaeft.initialen(modelData.name)
            titel: modelData.name
            text: [modelData.ansprechpartner, modelData.ort, modelData.aufgaben_offen > 0 ? (modelData.aufgaben_offen === 1 ? Sprache.t("1 Aufgabe", "1 task") : Sprache.t("%1 Aufgaben", "%1 tasks").arg(modelData.aufgaben_offen)) : "", modelData.offen_minuten > 0 ? Geschaeft.dauer(modelData.offen_minuten) + Sprache.t(" offen", " unbilled") : ""].filter(t => t !== "").join(" · ")
            wert: modelData.offen_cent > 0 ? Geschaeft.geld(modelData.offen_cent) : modelData.umsatz_jahr_cent > 0 ? Geschaeft.geld(modelData.umsatz_jahr_cent) : ""
            neben: modelData.offen_cent > 0 ? Sprache.t("offen", "open") : modelData.umsatz_jahr_cent > 0 ? Sprache.t("in %1", "in %1").arg(wurzel.jahr) : ""
            onGewaehlt: wurzel.zeige(modelData.id)
        }
    }

    Blatt {
        readonly property var k: wurzel.d?.kunde ?? {}
        id: blatt
        visible: wurzel.modus === "blatt" && wurzel.d !== null
        titel: k.name ?? ""
        zurueck: true
        onZurueckGewaehlt: wurzel.zeige(0)
        aktionen: [
            Knopf {
                symbol: "receipt_long"
                text: Sprache.t("Rechnung", "Invoice")
                onGedrueckt: Geschaeft.neu("rechnungen", wurzel.nr)
            },
            Knopf {
                symbol: "request_quote"
                text: Sprache.t("Angebot", "Quote")
                onGedrueckt: Geschaeft.neu("angebote", wurzel.nr)
            },
            Knopf {
                symbol: "play_arrow"
                text: Sprache.t("Zeit", "Time")
                Accessible.name: Sprache.t("Zeit für diesen Kunden starten", "Start time for this customer")
                enabled: !Geschaeft.schreibt
                onGedrueckt: Geschaeft.tue("zeit-start", { kunde_id: wurzel.nr, text: "" }, () => Geschaeft.melde(Sprache.t("Stoppuhr läuft für %1.", "Timer running for %1.").arg(blatt.k.name), true))
            },
            Knopf {
                symbol: "edit"
                text: Sprache.t("Bearbeiten", "Edit")
                onGedrueckt: wurzel.modus = "form"
            },
            Knopf {
                symbol: "delete"
                Accessible.name: Sprache.t("Löschen", "Delete")
                onGedrueckt: Geschaeft.frage(Sprache.t("%1 entfernen?", "Remove %1?").arg(blatt.k.name), Sprache.t("Gibt es schon Belege oder Systeme, bleiben sie erhalten und der Kunde verschwindet nur aus der Liste.", "If there are documents or systems, they stay and the customer only disappears from the list."), Sprache.t("Entfernen", "Remove"), true, () => Geschaeft.tue("kunde-loeschen", { id: wurzel.nr }, () => wurzel.zeige(0)))
            }
        ]
        // Auf einen Blick: was der Kunde gebracht hat, was offen ist, was noch abzurechnen ist.
        GridLayout {
            id: zahlen
            readonly property var w: wurzel.d?.zahlen ?? ({})
            Layout.fillWidth: true
            columns: width > 560 ? 3 : 1
            columnSpacing: 12
            rowSpacing: 12
            uniformCellWidths: true
            Repeater {
                model: [[Sprache.t("Eingenommen %1", "Received %1").arg(zahlen.w.jahr ?? ""), Geschaeft.geld(zahlen.w.umsatz_jahr_cent ?? 0), Sprache.t("insgesamt %1", "%1 in total").arg(Geschaeft.geld(zahlen.w.umsatz_cent ?? 0)), Optik.text],
                    [Sprache.t("Offen", "Open"), Geschaeft.geld(zahlen.w.offen_cent ?? 0), (zahlen.w.ueberfaellig ?? 0) > 0 ? ((zahlen.w.ueberfaellig === 1) ? Sprache.t("1 Rechnung überfällig", "1 invoice overdue") : Sprache.t("%1 Rechnungen überfällig", "%1 invoices overdue").arg(zahlen.w.ueberfaellig)) : Sprache.t("nichts überfällig", "nothing overdue"), (zahlen.w.ueberfaellig ?? 0) > 0 ? Optik.warnung : Optik.text],
                    [Sprache.t("Noch abzurechnen", "Not billed yet"), Geschaeft.dauer(zahlen.w.offen_minuten ?? 0), (zahlen.w.offen_zeiten ?? 0) === 1 ? Sprache.t("1 Eintrag", "1 entry") : Sprache.t("%1 Einträge", "%1 entries").arg(zahlen.w.offen_zeiten ?? 0), Optik.text]]
                Karte {
                    required property var modelData
                    required property int index
                    Layout.fillWidth: true
                    implicitHeight: 86
                    beruehrt: index === 2 && kachelMaus.containsMouse
                    MouseArea {
                        id: kachelMaus
                        anchors.fill: parent
                        enabled: index === 2
                        hoverEnabled: true
                        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
                        onClicked: Geschaeft.oeffne("arbeit", 0)
                    }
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
        Abschnitt {
            titel: Sprache.t("Aufgaben", "Tasks")
            Repeater {
                model: wurzel.d?.aufgaben ?? []
                AufgabeZeile {
                    required property var modelData
                    aufgabe: modelData
                    mitKunde: false
                    heute: Qt.formatDate(new Date(), "yyyy-MM-dd")
                }
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 8
                Feld {
                    id: aufgabeFeld
                    hinweis: Sprache.t("Neue Aufgabe für %1 …", "New task for %1 …").arg(blatt.k.name ?? "")
                    onAngenommen: aufgabeKnopf.gedrueckt()
                }
                Knopf {
                    id: aufgabeKnopf
                    symbol: "add"
                    Accessible.name: Sprache.t("Aufgabe hinzufügen", "Add task")
                    enabled: !Geschaeft.schreibt && aufgabeFeld.text.trim() !== ""
                    onGedrueckt: if (enabled)
                        Geschaeft.tue("aufgabe-speichern", { aufgabe: { text: aufgabeFeld.text, kunde_id: wurzel.nr } }, () => aufgabeFeld.text = "")
                }
            }
        }
        Abschnitt {
            titel: Sprache.t("Kontakt", "Contact")
            Paar {
                links: Sprache.t("Ansprechpartner", "Contact person")
                wert: blatt.k.ansprechpartner ?? ""
            }
            Paar {
                links: Sprache.t("Anschrift", "Address")
                wert: [blatt.k.strasse, ((blatt.k.plz ?? "") + " " + (blatt.k.ort ?? "")).trim(), blatt.k.land].filter(t => t).join(", ")
            }
            Paar {
                links: Sprache.t("E-Mail", "E-mail")
                wert: blatt.k.email ?? ""
            }
            Paar {
                links: Sprache.t("Telefon", "Phone")
                wert: blatt.k.telefon ?? ""
            }
            Paar {
                links: Sprache.t("USt-IdNr.", "VAT ID")
                wert: blatt.k.ust_id ?? ""
            }
        }
        Abschnitt {
            visible: (blatt.k.notizen ?? "") !== ""
            titel: Sprache.t("Notizen", "Notes")
            Schrift {
                Layout.fillWidth: true
                text: blatt.k.notizen ?? ""
                wrapMode: Text.Wrap
            }
        }
        Abschnitt {
            visible: (wurzel.d?.belege.length ?? 0) > 0
            titel: Sprache.t("Angebote und Rechnungen", "Quotes and invoices")
            // Höchstens so hoch wie ein halbes Fenster, darum auch bei vielen Belegen sparsam.
            ListView {
                Layout.fillWidth: true
                implicitHeight: Math.min(360, contentHeight)
                clip: true
                spacing: 6
                boundsBehavior: Flickable.StopAtBounds
                model: wurzel.d?.belege ?? []
                delegate: Zeile {
                    required property var modelData
                    width: ListView.view.width
                    titel: modelData.nummer ?? Geschaeft.name(modelData.art)
                    text: [Geschaeft.tag(modelData.datum), modelData.titel, modelData.tage_ueber ? Geschaeft.ueberfaelligSeit(modelData.tage_ueber) : ""].filter(t => t).join(" · ")
                    zustand: modelData.zustand
                    wert: Geschaeft.geld(modelData.brutto_cent)
                    onGewaehlt: Geschaeft.oeffne(modelData.art === "angebot" ? "angebote" : "rechnungen", modelData.id)
                }
            }
        }
        Abschnitt {
            visible: (wurzel.d?.systeme.length ?? 0) > 0
            titel: Sprache.t("Systeme", "Systems")
            Repeater {
                model: wurzel.d?.systeme ?? []
                Zeile {
                    required property var modelData
                    symbol: "dns"
                    titel: modelData.name
                    text: [modelData.art, modelData.webadresse].filter(t => t !== "").join(" · ")
                    onGewaehlt: Geschaeft.oeffne("systeme", modelData.id)
                }
            }
        }
    }

    Loader {
        anchors.fill: parent
        active: wurzel.modus === "form"
        sourceComponent: Blatt {
            id: form
            readonly property var k: wurzel.d?.kunde ?? ({})
            titel: wurzel.nr > 0 ? Sprache.t("Kunde bearbeiten", "Edit customer") : Sprache.t("Neuer Kunde", "New customer")
            zurueck: true
            onZurueckGewaehlt: wurzel.zeige(wurzel.nr)
            aktionen: Knopf {
                text: Sprache.t("Speichern", "Save")
                aktiv: true
                enabled: !Geschaeft.schreibt && name.text.trim() !== ""
                onGedrueckt: Geschaeft.tue("kunde-speichern", {
                    kunde: { id: wurzel.nr || null, name: name.text, ansprechpartner: person.text, strasse: strasse.text, plz: plz.text, ort: ort.text, land: land.text, email: email.text, telefon: telefon.text, ust_id: ust.text, notizen: notizen.text }
                }, o => wurzel.zeige(o.id))
            }
            Feld {
                id: name
                titel: Sprache.t("Firma oder Name", "Company or name")
                text: form.k.name ?? ""
            }
            Feld {
                id: person
                titel: Sprache.t("Ansprechpartner", "Contact person")
                text: form.k.ansprechpartner ?? ""
            }
            Feld {
                id: strasse
                titel: Sprache.t("Straße und Hausnummer", "Street and number")
                text: form.k.strasse ?? ""
            }
            RowLayout {
                spacing: 12
                Feld {
                    id: plz
                    Layout.maximumWidth: 120
                    titel: Sprache.t("PLZ", "Postcode")
                    text: form.k.plz ?? ""
                }
                Feld {
                    id: ort
                    titel: Sprache.t("Ort", "City")
                    text: form.k.ort ?? ""
                }
                Feld {
                    id: land
                    titel: Sprache.t("Land (nur Ausland)", "Country (if abroad)")
                    text: form.k.land ?? ""
                }
            }
            RowLayout {
                spacing: 12
                Feld {
                    id: email
                    titel: Sprache.t("E-Mail", "E-mail")
                    text: form.k.email ?? ""
                }
                Feld {
                    id: telefon
                    titel: Sprache.t("Telefon", "Phone")
                    text: form.k.telefon ?? ""
                }
            }
            Feld {
                id: ust
                titel: Sprache.t("USt-IdNr. (freiwillig)", "VAT ID (optional)")
                text: form.k.ust_id ?? ""
            }
            Feld {
                id: notizen
                titel: Sprache.t("Notizen (nur für dich)", "Notes (only for you)")
                mehrzeilig: true
                text: form.k.notizen ?? ""
            }
        }
    }
}
