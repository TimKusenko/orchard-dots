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
        visible: wurzel.modus === "liste"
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
        model: wurzel.kunden
        delegate: Zeile {
            required property var modelData
            width: ListView.view.width
            titel: modelData.name
            text: [modelData.ansprechpartner, modelData.ort].filter(t => t !== "").join(" · ")
            wert: modelData.offen_cent > 0 ? Geschaeft.geld(modelData.offen_cent) : ""
            neben: modelData.offen_cent > 0 ? Sprache.t("offen", "open") : ""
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
                    text: [Geschaeft.tag(modelData.datum), modelData.titel].filter(t => t !== "").join(" · ")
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
