import QtQuick
import QtQuick.Dialogs
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Eigene Angaben, Nummern, Export und Sicherungen.
Item {
    id: wurzel

    property var d: null
    property var sicherungen: []

    function zeige(id) {
        lade();
    }
    function lade() {
        // Auch bei beschädigter Datenbank muss das Einspielen erreichbar bleiben.
        Geschaeft.hole("sicherungen", {}, o => wurzel.sicherungen = o.sicherungen);
        Geschaeft.hole("firma", {}, o => {
            wurzel.d = o;
            formular.active = true;
        });
    }
    // Neu geladen und neu aufgebaut, damit kein Feld einen alten Wert behält (nächste Nummer!).
    function neu() {
        formular.active = false;
        d = null;
        lade();
    }
    function spieleEin(datei) {
        Geschaeft.hole("sicherung-pruefen", { datei: datei }, o => {
            let t = Sprache.t("Darin: %1 Kunden, %2 ausgestellte Belege, %3 Entwürfe, %4 Ausgaben.", "Contains: %1 customers, %2 issued documents, %3 drafts, %4 expenses.").arg(o.kunden).arg(o.belege).arg(o.entwuerfe).arg(o.ausgaben);
            if (o.fehlen && o.fehlen.length > 0)
                t += "\n\n" + Sprache.t("Achtung, diese ausgestellten Belege sind darin nicht enthalten:", "Careful, these issued documents are not included:") + "\n" + o.fehlen.join(", ");
            t += "\n\n" + Sprache.t("Der jetzige Stand wird vorher gesichert. Schon vergebene Nummern werden nicht noch einmal benutzt.", "The current state is backed up first. Numbers already used will not be used again.");
            Geschaeft.frage(Sprache.t("Diese Sicherung einspielen?", "Restore this backup?"), t, Sprache.t("Einspielen", "Restore"), true, () => Geschaeft.tue("einspielen", { datei: datei }, () => {
                wurzel.neu();
                Geschaeft.melde(Sprache.t("Die Sicherung ist eingespielt.", "The backup has been restored."), true);
            }));
        });
    }
    onVisibleChanged: if (visible)
        lade()
    Component.onCompleted: lade()

    Blatt {
        titel: Sprache.t("Firmendaten", "Company")
        aktionen: Knopf {
            text: Sprache.t("Speichern", "Save")
            aktiv: true
            enabled: !Geschaeft.schreibt && formular.item !== null
            onGedrueckt: formular.item.speichere()
        }
        Loader {
            id: formular
            Layout.fillWidth: true
            active: false
            sourceComponent: ColumnLayout {
                id: form
                readonly property var f: wurzel.d.firma
                spacing: 12
                function speichere() {
                    const n = {};
                    if (re.text !== String(wurzel.d.naechste.rechnung))
                        n.rechnung = re.text;
                    if (an.text !== String(wurzel.d.naechste.angebot))
                        n.angebot = an.text;
                    Geschaeft.tue("firma-speichern", {
                        firma: { name: name.text, inhaber: inhaber.text, strasse: strasse.text, plz: plz.text, ort: ort.text, land: land.text, email: email.text, telefon: telefon.text, webseite: webseite.text,
                            steuernummer: steuernummer.text, ust_id: ust.text, kleinunternehmer: ku.an, iban: iban.text, bic: bic.text, bank: bank.text, zahlungsziel: ziel.text,
                            muster_rechnung: musterRe.text, muster_angebot: musterAn.text },
                        naechste: n
                    }, () => {
                        Geschaeft.melde(Sprache.t("Gespeichert.", "Saved."), true);
                        wurzel.neu();
                    });
                }
                Abschnitt {
                    titel: Sprache.t("Steht auf deinen Rechnungen", "Shown on your invoices")
                    RowLayout {
                        spacing: 12
                        Feld {
                            id: name
                            titel: Sprache.t("Firma oder dein Name", "Company or your name")
                            text: form.f.name
                        }
                        Feld {
                            id: inhaber
                            titel: Sprache.t("Inhaber (falls anders)", "Owner (if different)")
                            text: form.f.inhaber
                        }
                    }
                    Feld {
                        id: strasse
                        titel: Sprache.t("Straße und Hausnummer", "Street and number")
                        text: form.f.strasse
                    }
                    RowLayout {
                        spacing: 12
                        Feld {
                            id: plz
                            Layout.maximumWidth: 120
                            titel: Sprache.t("PLZ", "Postcode")
                            text: form.f.plz
                        }
                        Feld {
                            id: ort
                            titel: Sprache.t("Ort", "City")
                            text: form.f.ort
                        }
                        Feld {
                            id: land
                            titel: Sprache.t("Land (freiwillig)", "Country (optional)")
                            text: form.f.land
                        }
                    }
                    RowLayout {
                        spacing: 12
                        Feld {
                            id: email
                            titel: Sprache.t("E-Mail", "E-mail")
                            text: form.f.email
                        }
                        Feld {
                            id: telefon
                            titel: Sprache.t("Telefon", "Phone")
                            text: form.f.telefon
                        }
                        Feld {
                            id: webseite
                            titel: Sprache.t("Webseite", "Website")
                            text: form.f.webseite
                        }
                    }
                }
                Abschnitt {
                    titel: Sprache.t("Steuer", "Tax")
                    RowLayout {
                        spacing: 12
                        Feld {
                            id: steuernummer
                            titel: Sprache.t("Steuernummer", "Tax number")
                            text: form.f.steuernummer
                        }
                        Feld {
                            id: ust
                            titel: Sprache.t("oder USt-IdNr.", "or VAT ID")
                            text: form.f.ust_id
                        }
                    }
                    RowLayout {
                        spacing: 12
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 1
                            Schrift {
                                Layout.fillWidth: true
                                text: Sprache.t("Kleinunternehmer nach § 19 UStG", "Small business under § 19 UStG")
                            }
                            Schrift {
                                Layout.fillWidth: true
                                text: Sprache.t("Rechnungen ohne Umsatzsteuer, mit dem nötigen Hinweis. Gilt für alles, was du ab jetzt ausstellst.", "Invoices without VAT, with the required note. Applies to everything you issue from now on.")
                                leise: true
                                groesse: Optik.klein
                                wrapMode: Text.Wrap
                            }
                        }
                        Schalter {
                            id: ku
                            an: form.f.kleinunternehmer
                            name: Sprache.t("Kleinunternehmer", "Small business")
                            onUmgeschaltet: neu => an = neu
                        }
                    }
                }
                Abschnitt {
                    titel: Sprache.t("Zahlung", "Payment")
                    Feld {
                        id: iban
                        titel: "IBAN"
                        text: form.f.iban
                    }
                    RowLayout {
                        spacing: 12
                        Feld {
                            id: bank
                            titel: Sprache.t("Bank", "Bank")
                            text: form.f.bank
                        }
                        Feld {
                            id: bic
                            titel: Sprache.t("BIC (freiwillig)", "BIC (optional)")
                            text: form.f.bic
                        }
                        Feld {
                            id: ziel
                            titel: Sprache.t("Zahlbar in Tagen", "Payable within days")
                            text: form.f.zahlungsziel
                        }
                    }
                }
                Abschnitt {
                    titel: Sprache.t("Nummern", "Numbers")
                    Schrift {
                        Layout.fillWidth: true
                        text: Sprache.t("{JJJJ} ist das Jahr, {NNN} die laufende Nummer mit mindestens drei Stellen. Jedes Jahr beginnt sie neu. Stornorechnungen zählen in derselben Reihe.", "{JJJJ} is the year, {NNN} the running number with at least three digits. It restarts every year. Cancellations share the invoice sequence.")
                        leise: true
                        groesse: Optik.klein
                        wrapMode: Text.Wrap
                    }
                    RowLayout {
                        spacing: 12
                        Feld {
                            id: musterRe
                            titel: Sprache.t("Rechnungen", "Invoices")
                            text: form.f.muster_rechnung
                        }
                        Feld {
                            id: re
                            Layout.maximumWidth: 150
                            titel: Sprache.t("Nächste Nummer %1", "Next number %1").arg(wurzel.d.jahr)
                            text: wurzel.d.naechste.rechnung
                        }
                    }
                    RowLayout {
                        spacing: 12
                        Feld {
                            id: musterAn
                            titel: Sprache.t("Angebote", "Quotes")
                            text: form.f.muster_angebot
                        }
                        Feld {
                            id: an
                            Layout.maximumWidth: 150
                            titel: Sprache.t("Nächste Nummer %1", "Next number %1").arg(wurzel.d.jahr)
                            text: wurzel.d.naechste.angebot
                        }
                    }
                }
            }
        }
        Abschnitt {
            visible: wurzel.d !== null && !wurzel.d.typst
            titel: Sprache.t("Für PDFs fehlt noch ein Programm", "One program is missing for PDFs")
            Schrift {
                Layout.fillWidth: true
                text: Sprache.t("Ohne typst lässt sich nichts ausstellen. Im Terminal installieren:", "Nothing can be issued without typst. Install it in the terminal:") + "\nsudo pacman -S typst"
                wrapMode: Text.Wrap
            }
        }
        Abschnitt {
            titel: Sprache.t("Daten", "Data")
            Schrift {
                Layout.fillWidth: true
                text: Sprache.t("Vor der ersten Änderung am Tag legt Orchard eine Sicherung an, die letzten 30 bleiben. Sie liegen auf diesem Gerät. Exportiere darum regelmäßig alles und bewahre die Datei woanders auf.", "Before the first change of the day Orchard creates a backup; the last 30 are kept. They are stored on this device, so export everything regularly and keep the file elsewhere.")
                leise: true
                groesse: Optik.klein
                wrapMode: Text.Wrap
            }
            Flow {
                Layout.fillWidth: true
                spacing: 8
                Knopf {
                    symbol: "archive"
                    text: Sprache.t("Alles exportieren", "Export everything")
                    onGedrueckt: Geschaeft.hole("export", { zeigen: true }, o => Geschaeft.melde(Sprache.t("Gespeichert: ", "Saved: ") + o.pfad, true))
                }
                Knopf {
                    symbol: "folder_open"
                    text: Sprache.t("Ordner zeigen", "Show folder")
                    onGedrueckt: Geschaeft.hole("ordner", {})
                }
                Knopf {
                    symbol: "upload_file"
                    text: Sprache.t("Aus Datei einspielen …", "Restore from file …")
                    onGedrueckt: datei.open()
                }
            }
            ListView {
                Layout.fillWidth: true
                implicitHeight: Math.min(230, contentHeight)
                clip: true
                spacing: 6
                boundsBehavior: Flickable.StopAtBounds
                model: wurzel.sicherungen
                delegate: Zeile {
                    required property var modelData
                    width: ListView.view.width
                    implicitHeight: 44
                    symbol: "history"
                    titel: modelData.name.startsWith("geschaeft-") ? Sprache.t("Stand vor dem ", "State before ") + Geschaeft.tag(modelData.name.slice(10, 20)) : modelData.name.startsWith("vor-einspielen-") ? Sprache.t("Vor dem Einspielen am ", "Before restoring on ") + Geschaeft.tag(modelData.name.slice(15, 25)) : modelData.name
                    neben: Math.max(1, Math.round(modelData.bytes / 1024)) + " KB"
                    onGewaehlt: wurzel.spieleEin(modelData.pfad)
                }
            }
        }
        Abschnitt {
            titel: Sprache.t("Gut zu wissen", "Good to know")
            Schrift {
                Layout.fillWidth: true
                text: Sprache.t("Dieses Programm hilft beim Schreiben und Sortieren. Es ersetzt keine Steuerberatung und ist nicht zertifiziert.\n\nE-Rechnungen (XRechnung, ZUGFeRD) kann es noch nicht, es erzeugt nur PDFs. Für Rechnungen an Firmen in Deutschland wird die E-Rechnung schrittweise Pflicht. Ob und wie lange für dich noch eine Übergangsfrist oder Ausnahme gilt, klärst du am besten mit dem Finanzamt oder einer Steuerberatung.", "This program helps you write and organise. It does not replace tax advice and is not certified.\n\nIt cannot create e-invoices (XRechnung, ZUGFeRD) yet, only PDFs. For invoices to businesses in Germany, e-invoices are becoming mandatory step by step. Check with the tax office or a tax adviser whether a transition period or exemption still applies to you.")
                leise: true
                wrapMode: Text.Wrap
            }
        }
        FileDialog {
            id: datei
            title: Sprache.t("Sicherung auswählen", "Choose backup")
            nameFilters: [Sprache.t("Sicherungen", "Backups") + " (*.zip *.db)"]
            onAccepted: wurzel.spieleEin(String(selectedFile))
        }
    }
}
