import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.dienste
import qs.bausteine

// Ein Angebot, eine Rechnung oder ein Storno ansehen und damit arbeiten.
Blatt {
    id: wurzel

    property var d: null
    readonly property var b: d?.beleg ?? ({})
    readonly property bool entwurf: b.zustand === "entwurf"
    readonly property bool rechnung: b.art === "rechnung" && !entwurf
    property string offen: "" // zahlung, storno
    signal bearbeiten

    titel: (b.nummer ?? Geschaeft.name(b.art ?? "") + " · " + Sprache.t("Entwurf", "Draft"))
    zurueck: true

    function pdf(daten) {
        Geschaeft.hole("pdf", Object.assign({ id: b.id, oeffnen: true }, daten));
    }
    function stelleAus() {
        const was = Geschaeft.name(b.art);
        Geschaeft.frage(Sprache.t("%1 ausstellen?", "Issue %1?").arg(was), Sprache.t("%1 an %2 über %3.\n\nDanach bekommt der Beleg seine Nummer und das heutige Datum und lässt sich nicht mehr ändern. Eine Rechnung kannst du dann nur noch stornieren.", "%1 to %2 for %3.\n\nThe document then gets its number and today's date and can no longer be changed. An invoice can only be cancelled afterwards.").arg(was).arg(b.empfaenger.name).arg(Geschaeft.geld(b.brutto_cent)), Sprache.t("Ausstellen", "Issue"), false, () => Geschaeft.tue("beleg-ausstellen", { id: b.id, erwartet_cent: b.brutto_cent }, o => Geschaeft.melde(Sprache.t("%1 ist ausgestellt.", "%1 has been issued.").arg(o.nummer), true)));
    }

    aktionen: [
        Knopf {
            visible: wurzel.entwurf
            symbol: "edit"
            text: Sprache.t("Bearbeiten", "Edit")
            onGedrueckt: wurzel.bearbeiten()
        },
        Knopf {
            symbol: "picture_as_pdf"
            text: wurzel.entwurf ? Sprache.t("Vorschau", "Preview") : Sprache.t("PDF öffnen", "Open PDF")
            onGedrueckt: wurzel.pdf({})
        },
        Knopf {
            visible: wurzel.entwurf
            symbol: "task_alt"
            text: Sprache.t("Ausstellen", "Issue")
            aktiv: true
            enabled: !Geschaeft.schreibt && (wurzel.d?.fehlt.length ?? 1) === 0
            onGedrueckt: wurzel.stelleAus()
        },
        Knopf {
            visible: !wurzel.entwurf
            symbol: "mail"
            text: Sprache.t("E-Mail vorbereiten", "Prepare e-mail")
            onGedrueckt: Geschaeft.hole("mail", { id: wurzel.b.id }, () => Geschaeft.melde(Sprache.t("Dein Mailprogramm öffnet sich. Prüfe, ob das PDF angehängt ist. Gesendet wird erst, wenn du es abschickst.", "Your mail app is opening. Check that the PDF is attached. Nothing is sent until you send it."), true))
        },
        Knopf {
            visible: !wurzel.entwurf
            symbol: "folder_open"
            text: Sprache.t("Ordner", "Folder")
            onGedrueckt: Geschaeft.hole("ordner", { was: "rechnungen" })
        },
        Knopf {
            visible: wurzel.entwurf
            symbol: "delete"
            Accessible.name: Sprache.t("Entwurf löschen", "Delete draft")
            onGedrueckt: Geschaeft.frage(Sprache.t("Entwurf löschen?", "Delete draft?"), Sprache.t("Er hat noch keine Nummer und verschwindet ganz.", "It has no number yet and will be gone completely."), Sprache.t("Löschen", "Delete"), true, () => Geschaeft.tue("beleg-loeschen", { id: wurzel.b.id }, () => wurzel.zurueckGewaehlt()))
        }
    ]

    Abschnitt {
        visible: (wurzel.d?.fehlt.length ?? 0) > 0
        titel: Sprache.t("Vor dem Ausstellen fehlt noch", "Still missing before issuing")
        Repeater {
            model: wurzel.d?.fehlt ?? []
            Zeile {
                required property var modelData
                implicitHeight: 40
                symbol: "error"
                titel: Sprache.deutsch ? modelData.de : modelData.en
                onGewaehlt: modelData.wo === "firma" ? Geschaeft.oeffne("firma", 0) : modelData.wo === "kunde" ? Geschaeft.oeffne("kunden", wurzel.b.kunde_id) : wurzel.bearbeiten()
            }
        }
    }

    Abschnitt {
        RowLayout {
            Layout.fillWidth: true
            spacing: 12
            Schrift {
                Layout.fillWidth: true
                text: wurzel.b.empfaenger?.name ?? ""
                stufe: "ueberschrift"
            }
            Marke {
                zustand: wurzel.b.zustand ?? ""
            }
        }
        Paar {
            links: Sprache.t("Betreff", "Subject")
            wert: wurzel.b.titel ?? ""
        }
        Paar {
            links: Sprache.t("Datum", "Date")
            wert: Geschaeft.tag(wurzel.b.datum)
        }
        Paar {
            links: Sprache.t("Leistung", "Service")
            wert: [wurzel.b.leistung_von, wurzel.b.leistung_bis].filter(t => t).map(Geschaeft.tag).join(" – ")
        }
        Paar {
            links: Sprache.t("Gültig bis", "Valid until")
            wert: Geschaeft.tag(wurzel.b.gueltig_bis)
        }
        Paar {
            links: Sprache.t("Fällig am", "Due on")
            wert: wurzel.rechnung ? Geschaeft.tag(wurzel.b.faellig_am) + ((wurzel.b.tage_ueber ?? 0) > 0 ? " · " + Geschaeft.ueberfaelligSeit(wurzel.b.tage_ueber) : "") : ""
        }
        Paar {
            links: Sprache.t("Storniert durch", "Cancelled by")
            wert: wurzel.b.storno_nummer ?? ""
        }
        Paar {
            links: Sprache.t("Grund", "Reason")
            wert: wurzel.b.grund ?? ""
        }
    }

    Zeile {
        visible: (wurzel.b.storno_von ?? 0) > 0 || (wurzel.b.storno_id ?? 0) > 0
        symbol: "link"
        titel: (wurzel.b.storno_von ?? 0) > 0 ? Sprache.t("Zur stornierten Rechnung", "To the cancelled invoice") : Sprache.t("Zur Stornorechnung", "To the cancellation invoice")
        onGewaehlt: Geschaeft.oeffne("rechnungen", wurzel.b.storno_von || wurzel.b.storno_id)
    }
    Zeile {
        visible: wurzel.b.art === "angebot" && (wurzel.d?.folge_id ?? 0) > 0
        symbol: "link"
        titel: Sprache.t("Zur Rechnung", "To the invoice")
        onGewaehlt: Geschaeft.oeffne("rechnungen", wurzel.d.folge_id)
    }

    Abschnitt {
        titel: Sprache.t("Positionen", "Items")
        Repeater {
            model: wurzel.d?.positionen ?? []
            RowLayout {
                id: p
                required property var modelData
                required property int index
                Layout.fillWidth: true
                spacing: 12
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Schrift {
                        Layout.fillWidth: true
                        text: p.modelData.text
                        wrapMode: Text.Wrap
                    }
                    Schrift {
                        Layout.fillWidth: true
                        text: (p.modelData.menge + " " + p.modelData.einheit).trim() + " × " + Geschaeft.geld(p.modelData.preis_cent) + (wurzel.d.kleinunternehmer ? "" : " · " + p.modelData.satz + " %")
                        stufe: "klein"
                    }
                }
                Schrift {
                    Layout.alignment: Qt.AlignTop
                    text: Geschaeft.geld(wurzel.d.summen.zeilen[p.index])
                }
            }
        }
    }
    Summen {
        s: wurzel.d?.summen ?? null
        kleinunternehmer: wurzel.d?.kleinunternehmer ?? false
    }

    // Angebot: wie ging es aus?
    Flow {
        Layout.fillWidth: true
        visible: wurzel.b.art === "angebot" && !wurzel.entwurf && !wurzel.d.folge_id
        spacing: 8
        Knopf {
            symbol: "receipt_long"
            text: Sprache.t("In Rechnung umwandeln", "Turn into invoice")
            aktiv: true
            enabled: !Geschaeft.schreibt
            onGedrueckt: Geschaeft.tue("umwandeln", { id: wurzel.b.id }, o => Geschaeft.oeffne("rechnungen", o.id))
        }
        Knopf {
            visible: wurzel.b.zustand !== "angenommen"
            text: Sprache.t("Angenommen", "Accepted")
            onGedrueckt: Geschaeft.tue("entscheid", { id: wurzel.b.id, entscheid: "angenommen" })
        }
        Knopf {
            visible: wurzel.b.zustand !== "abgelehnt"
            text: Sprache.t("Abgelehnt", "Declined")
            onGedrueckt: Geschaeft.tue("entscheid", { id: wurzel.b.id, entscheid: "abgelehnt" })
        }
    }

    Abschnitt {
        visible: wurzel.rechnung
        titel: Sprache.t("Zahlungen", "Payments")
        Repeater {
            model: wurzel.d?.zahlungen ?? []
            Paar {
                required property var modelData
                links: [Geschaeft.tag(modelData.datum), modelData.notiz].filter(t => t !== "").join(" · ")
                wert: Geschaeft.geld(modelData.cent)
            }
        }
        Paar {
            stark: true
            links: wurzel.b.erstatten_cent > 0 ? Sprache.t("Noch zurückzuzahlen", "Still to refund") : Sprache.t("Noch offen", "Still open")
            wert: wurzel.rechnung ? Geschaeft.geld(wurzel.b.erstatten_cent || wurzel.b.offen_cent) : ""
        }
        Flow {
            Layout.fillWidth: true
            visible: wurzel.offen === ""
            spacing: 8
            Knopf {
                visible: wurzel.b.offen_cent > 0 || wurzel.b.bezahlt_cent > 0
                symbol: "payments"
                text: wurzel.b.offen_cent > 0 ? Sprache.t("Zahlung eintragen", "Record payment") : Sprache.t("Rückzahlung eintragen", "Record refund")
                aktiv: wurzel.b.offen_cent > 0
                onGedrueckt: wurzel.offen = "zahlung"
            }
            Knopf {
                visible: !wurzel.b.storno_id
                symbol: "block"
                text: Sprache.t("Stornieren", "Cancel invoice")
                onGedrueckt: wurzel.offen = "storno"
            }
            Knopf {
                symbol: "file_copy"
                text: Sprache.t("Kopie als PDF", "Copy as PDF")
                flach: true
                onGedrueckt: wurzel.pdf({ kopie: true })
            }
        }
        Loader {
            Layout.fillWidth: true
            active: wurzel.offen === "zahlung"
            visible: active
            sourceComponent: ColumnLayout {
                spacing: 10
                RowLayout {
                    spacing: 12
                    Feld {
                        id: betrag
                        titel: Sprache.t("Betrag (Minus = Rückzahlung oder Korrektur)", "Amount (minus = refund or correction)")
                        rechts: true
                        text: Geschaeft.feldbetrag(wurzel.b.offen_cent > 0 ? wurzel.b.offen_cent : -wurzel.b.bezahlt_cent)
                    }
                    Datumsfeld {
                        id: am
                        leerErlaubt: false
                        Layout.maximumWidth: 150
                        titel: Sprache.t("Datum", "Date")
                        text: Geschaeft.heute()
                    }
                }
                Feld {
                    id: notiz
                    titel: Sprache.t("Notiz (freiwillig)", "Note (optional)")
                }
                Row {
                    spacing: 8
                    Knopf {
                        text: Sprache.t("Eintragen", "Record")
                        aktiv: true
                        enabled: !Geschaeft.schreibt
                        onGedrueckt: Geschaeft.tue("zahlung", { id: wurzel.b.id, betrag: betrag.text, datum: am.text, notiz: notiz.text }, () => wurzel.offen = "")
                    }
                    Knopf {
                        text: Sprache.t("Abbrechen", "Cancel")
                        onGedrueckt: wurzel.offen = ""
                    }
                }
            }
        }
        Loader {
            Layout.fillWidth: true
            active: wurzel.offen === "storno"
            visible: active
            sourceComponent: ColumnLayout {
                spacing: 10
                Feld {
                    id: grund
                    titel: Sprache.t("Grund (steht auf der Stornorechnung, freiwillig)", "Reason (shown on the cancellation, optional)")
                }
                Row {
                    spacing: 8
                    Knopf {
                        text: Sprache.t("Stornorechnung ausstellen", "Issue cancellation")
                        farbe: Optik.warnung
                        enabled: !Geschaeft.schreibt
                        onGedrueckt: Geschaeft.frage(Sprache.t("%1 stornieren?", "Cancel %1?").arg(wurzel.b.nummer), Sprache.t("Es wird eine Stornorechnung über %1 mit eigener Nummer ausgestellt. Das lässt sich nicht zurücknehmen.", "A cancellation invoice for %1 with its own number will be issued. This cannot be undone.").arg(Geschaeft.geld(-wurzel.b.brutto_cent)), Sprache.t("Stornieren", "Cancel invoice"), true, () => Geschaeft.tue("storno", { id: wurzel.b.id, grund: grund.text }, o => {
                            Geschaeft.melde(Sprache.t("%1 ist ausgestellt.", "%1 has been issued.").arg(o.nummer), true);
                            Geschaeft.oeffne("rechnungen", o.id);
                        }))
                    }
                    Knopf {
                        text: Sprache.t("Abbrechen", "Back")
                        onGedrueckt: wurzel.offen = ""
                    }
                }
            }
        }
    }

    // Mahnwesen: Erinnerung, 1. und 2. Mahnung, jede mit eigener Frist und archiviertem PDF.
    Abschnitt {
        id: mahn
        readonly property var liste: wurzel.d?.mahnungen ?? []
        readonly property var naechste: wurzel.d?.mahnen ?? null
        visible: wurzel.rechnung && (liste.length > 0 || naechste !== null)
        titel: Sprache.t("Mahnungen", "Reminders")
        Repeater {
            model: mahn.liste
            RowLayout {
                id: mz
                required property var modelData
                Layout.fillWidth: true
                spacing: 8
                Zeile {
                    symbol: mz.modelData.stufe === 1 ? "notifications" : "priority_high"
                    titel: Geschaeft.mahnName(mz.modelData.stufe)
                    text: Sprache.t("am %1 · Frist bis %2 · %3 offen", "on %1 · deadline %2 · %3 open").arg(Geschaeft.tag(mz.modelData.datum)).arg(Geschaeft.tag(mz.modelData.frist)).arg(Geschaeft.geld(mz.modelData.offen_cent))
                    knopf: Sprache.t("PDF", "PDF")
                    onGewaehlt: Geschaeft.hole("mahnung-pdf", { id: mz.modelData.id, oeffnen: true })
                }
                Knopf {
                    symbol: "mail"
                    Accessible.name: Sprache.t("E-Mail vorbereiten", "Prepare e-mail")
                    onGedrueckt: Geschaeft.hole("mahnung-mail", { id: mz.modelData.id }, () => Geschaeft.melde(Sprache.t("Dein Mailprogramm öffnet sich mit der Mahnung im Anhang. Gesendet wird erst, wenn du es abschickst.", "Your mail app is opening with the reminder attached. Nothing is sent until you send it."), true))
                }
            }
        }
        Schrift {
            Layout.fillWidth: true
            visible: mahn.naechste !== null && !mahn.naechste.jetzt
            text: Sprache.t("%1 geht ab dem %2 – vorher läuft noch die Frist.", "%1 is possible after %2 – the deadline is still running.").arg(Geschaeft.mahnName(mahn.naechste?.stufe ?? 1)).arg(Geschaeft.tag(mahn.naechste?.ab ?? ""))
            stufe: "klein"
            wrapMode: Text.Wrap
        }
        Flow {
            Layout.fillWidth: true
            visible: mahn.naechste !== null && mahn.naechste.jetzt
            spacing: 8
            Knopf {
                symbol: "notification_add"
                text: Sprache.t("%1 erstellen", "Create %1").arg(Geschaeft.mahnName(mahn.naechste?.stufe ?? 1))
                aktiv: true
                enabled: !Geschaeft.schreibt
                onGedrueckt: {
                    const tage = Einstellungen.wert("geschaeft.mahnFrist", 10);
                    Geschaeft.frage(Sprache.t("%1 erstellen?", "Create %1?").arg(Geschaeft.mahnName(mahn.naechste.stufe)), Sprache.t("Für %1 über %2 offen. Die neue Frist ist %3 Tage. Das PDF wird archiviert und lässt sich danach nicht mehr ändern.", "For %1 with %2 open. The new deadline is %3 days. The PDF is archived and cannot be changed afterwards.").arg(wurzel.b.nummer).arg(Geschaeft.geld(wurzel.b.offen_cent)).arg(tage), Sprache.t("Erstellen", "Create"), false, () => Geschaeft.tue("mahnung", { id: wurzel.b.id, frist_tage: tage, oeffnen: true }, o => Geschaeft.melde(Sprache.t("%1 ist erstellt und geöffnet. Frist bis %2.", "%1 created and opened. Deadline %2.").arg(Geschaeft.mahnName(o.stufe)).arg(Geschaeft.tag(o.frist)), true)));
                }
            }
        }
    }
}
