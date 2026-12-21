import QtQuick
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam

// Erste Einrichtung, ein Schritt nach dem anderen: einschalten, Name und Anschrift, Steuer, Zahlung.
// Gespeichert wird über dasselbe „firma-speichern“ wie auf der Seite Firmendaten; Nummern bleiben unberührt.
Item {
    id: wurzel

    property var firma: null // gespeicherte Angaben, Grundlage für das Zusammenführen
    property string schritt: "an" // an | name | steuer | zahlung
    property bool spaeter: false
    property bool speichert: false
    property bool leer: false // noch nie Firmendaten gespeichert
    // Sichtbar, solange aus oder bis die Firmendaten zum ersten Mal gespeichert sind („Später“ schiebt auf).
    readonly property bool zeigt: !Geschaeft.an || (leer && !spaeter)
    property var neu: ({})

    function lade() {
        if (Geschaeft.an)
            Geschaeft.hole("firma", {}, o => {
                wurzel.firma = o.firma;
                wurzel.leer = o.leer;
                wurzel.neu = Object.assign({}, o.firma);
                if (wurzel.schritt === "an")
                    wurzel.schritt = "name";
            });
    }
    function setze(k, w) {
        const n = Object.assign({}, neu);
        n[k] = w;
        neu = n;
    }
    function speichere() {
        speichert = true;
        Geschaeft.tue("firma-speichern", { firma: neu, naechste: {} }, () => {
            speichert = false;
            spaeter = true;
            Geschaeft.melde(Sprache.t("Fertig eingerichtet. Deine Angaben stehen jetzt auf jeder Rechnung.", "All set. Your details now appear on every invoice."), true);
            lade();
        });
    }
    Component.onCompleted: lade()
    Connections {
        target: Geschaeft
        function onAnChanged() {
            wurzel.lade();
        }
        function onSchreibtChanged() {
            if (!Geschaeft.schreibt)
                wurzel.speichert = false;
        }
    }

    Loader {
        anchors.fill: parent
        active: wurzel.zeigt
        sourceComponent: !Geschaeft.an ? an : ({ name: nameSchritt, steuer: steuer, zahlung: zahlung })[wurzel.schritt] ?? nameSchritt
    }

    Component {
        id: an
        Schritt {
            breite: 480
            nummer: 1
            von: 4
            symbol: "storefront"
            frage: Sprache.t("Geschäft einrichten", "Set up business")
            text: Sprache.t("Für Selbstständige und kleine Firmen in Deutschland: Kunden, Angebote und Rechnungen als PDF, Ausgaben mit Belegen und die Wartung von Servern und Kundenseiten.", "For freelancers and small companies in Germany: customers, quotes and invoices as PDF, expenses with receipts, and maintenance of servers and customer sites.")
            haupt: Sprache.t("Einschalten", "Turn on")
            hauptSymbol: "power_settings_new"
            onWeiter: Einstellungen.setze("geschaeft.an", true)
            Karte {
                width: parent.width
                implicitHeight: gut.implicitHeight + 28
                Schrift {
                    id: gut
                    x: 14
                    y: 14
                    width: parent.width - 28
                    text: Sprache.t("Alles bleibt auf diesem Gerät. Es wird nichts von selbst verschickt, ausgestellt oder aktualisiert. Das Programm ersetzt keine Steuerberatung.", "Everything stays on this device. Nothing is sent, issued or updated by itself. It does not replace tax advice.")
                    leise: true
                    groesse: Optik.klein
                    lineHeight: 1.2
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                }
            }
        }
    }

    Component {
        id: nameSchritt
        Schritt {
            breite: 480
            nummer: 2
            von: 4
            symbol: "badge"
            frage: Sprache.t("Wer stellt die Rechnungen aus?", "Who issues the invoices?")
            text: Sprache.t("Das steht oben auf jeder Rechnung und jedem Angebot.", "This appears at the top of every invoice and quote.")
            haupt: Sprache.t("Weiter", "Continue")
            hauptSymbol: "arrow_forward"
            hauptGeht: (wurzel.neu.name ?? "").trim() !== "" && (wurzel.neu.strasse ?? "").trim() !== "" && (wurzel.neu.plz ?? "").trim() !== "" && (wurzel.neu.ort ?? "").trim() !== ""
            neben: Sprache.t("Später", "Later")
            onNebenGewaehlt: wurzel.spaeter = true
            onWeiter: wurzel.schritt = "steuer"
            Feld {
                width: parent.width
                titel: Sprache.t("Firma oder dein Name", "Company or your name")
                text: wurzel.neu.name ?? ""
                onGeaendert: t => wurzel.setze("name", t)
                Component.onCompleted: fokus()
            }
            Feld {
                width: parent.width
                titel: Sprache.t("Straße und Hausnummer", "Street and number")
                text: wurzel.neu.strasse ?? ""
                onGeaendert: t => wurzel.setze("strasse", t)
            }
            Row {
                width: parent.width
                spacing: 12
                Feld {
                    width: 110
                    titel: Sprache.t("PLZ", "Postcode")
                    text: wurzel.neu.plz ?? ""
                    onGeaendert: t => wurzel.setze("plz", t)
                }
                Feld {
                    width: parent.width - 122
                    titel: Sprache.t("Ort", "City")
                    text: wurzel.neu.ort ?? ""
                    onGeaendert: t => wurzel.setze("ort", t)
                }
            }
        }
    }

    Component {
        id: steuer
        Schritt {
            breite: 480
            zurueck: true
            onZurueckGewaehlt: wurzel.schritt = "name"
            nummer: 3
            von: 4
            symbol: "account_balance"
            frage: Sprache.t("Wie rechnest du Umsatzsteuer ab?", "How do you handle VAT?")
            text: Sprache.t("Im Zweifel fragst du dein Finanzamt. Ändern kannst du es später unter Firmendaten.", "If unsure, ask your tax office. You can change it later under Company.")
            haupt: Sprache.t("Weiter", "Continue")
            hauptSymbol: "arrow_forward"
            hauptGeht: (wurzel.neu.steuernummer ?? "").trim() !== "" || (wurzel.neu.ust_id ?? "").trim() !== ""
            onWeiter: wurzel.schritt = "zahlung"
            WahlKarte {
                width: parent.width
                symbol: "receipt"
                titel: Sprache.t("Mit Umsatzsteuer", "With VAT")
                text: Sprache.t("Rechnungen weisen die Umsatzsteuer aus.", "Invoices show VAT.")
                gewaehlt: !(wurzel.neu.kleinunternehmer ?? false)
                onGedrueckt: wurzel.setze("kleinunternehmer", false)
            }
            WahlKarte {
                width: parent.width
                symbol: "savings"
                titel: Sprache.t("Kleinunternehmer nach § 19 UStG", "Small business under § 19 UStG")
                text: Sprache.t("Ohne Umsatzsteuer, mit dem nötigen Hinweis auf jeder Rechnung.", "Without VAT, with the required note on every invoice.")
                gewaehlt: wurzel.neu.kleinunternehmer ?? false
                onGedrueckt: wurzel.setze("kleinunternehmer", true)
            }
            Row {
                width: parent.width
                spacing: 12
                Feld {
                    width: (parent.width - 12) / 2
                    titel: Sprache.t("Steuernummer", "Tax number")
                    text: wurzel.neu.steuernummer ?? ""
                    onGeaendert: t => wurzel.setze("steuernummer", t)
                }
                Feld {
                    width: (parent.width - 12) / 2
                    titel: Sprache.t("oder USt-IdNr.", "or VAT ID")
                    text: wurzel.neu.ust_id ?? ""
                    onGeaendert: t => wurzel.setze("ust_id", t)
                }
            }
        }
    }

    Component {
        id: zahlung
        Schritt {
            breite: 480
            zurueck: true
            onZurueckGewaehlt: wurzel.schritt = "steuer"
            nummer: 4
            von: 4
            symbol: "payments"
            frage: Sprache.t("Wohin soll man zahlen?", "Where should people pay?")
            text: Sprache.t("Die Bankverbindung steht unten auf der Rechnung. Du kannst sie auch leer lassen.", "The bank details appear at the bottom of the invoice. You can leave them empty.")
            haupt: Sprache.t("Fertig", "Done")
            hauptSymbol: "check"
            beschaeftigt: wurzel.speichert
            onWeiter: wurzel.speichere()
            Feld {
                width: parent.width
                titel: "IBAN"
                befehl: true
                text: wurzel.neu.iban ?? ""
                onGeaendert: t => wurzel.setze("iban", t)
            }
            Row {
                width: parent.width
                spacing: 12
                Feld {
                    width: parent.width - 152
                    titel: Sprache.t("Bank", "Bank")
                    text: wurzel.neu.bank ?? ""
                    onGeaendert: t => wurzel.setze("bank", t)
                }
                Feld {
                    width: 140
                    titel: Sprache.t("Zahlbar in Tagen", "Payable within days")
                    text: String(wurzel.neu.zahlungsziel ?? "")
                    onGeaendert: t => wurzel.setze("zahlungsziel", t)
                }
            }
        }
    }
}
