import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Entwurf schreiben oder ändern.
Blatt {
    id: wurzel

    property string art: "rechnung"
    property var d: null
    property int kunde: 0
    readonly property var b: d?.beleg ?? ({})
    readonly property bool angebot: art === "angebot"
    property var kunden: []
    property bool ku: d?.kleinunternehmer ?? false
    signal gespeichert(int id)

    titel: d ? Sprache.t("Entwurf bearbeiten", "Edit draft") : angebot ? Sprache.t("Neues Angebot", "New quote") : Sprache.t("Neue Rechnung", "New invoice")
    zurueck: true
    Component.onCompleted: {
        Geschaeft.hole("kunden", {}, o => wurzel.kunden = o.kunden);
        Geschaeft.hole("firma", {}, o => {
            wurzel.ku = o.firma.kleinunternehmer;
            ziel.hinweis = String(o.firma.zahlungsziel);
        });
    }
    aktionen: Knopf {
        text: Sprache.t("Als Entwurf speichern", "Save as draft")
        aktiv: true
        enabled: !Geschaeft.schreibt && wer.wahl > 0
        onGedrueckt: Geschaeft.tue("beleg-speichern", {
            beleg: { id: wurzel.b.id ?? null, art: wurzel.art, kunde_id: wer.wahl, titel: titel.text, einleitung: einleitung.text, schluss: schluss.text, leistung_von: von.text, leistung_bis: bis.text,
                gueltig_bis: gueltig.text, zahlungsziel: ziel.text, steuerhinweis: steuer.text, positionen: positionen.werte() }
        }, o => wurzel.gespeichert(o.id))
    }

    Zeile {
        visible: wurzel.kunden.length === 0
        symbol: "person_add"
        titel: Sprache.t("Lege zuerst einen Kunden an", "Add a customer first")
        text: Sprache.t("Rechnungen und Angebote gehen immer an einen Kunden.", "Invoices and quotes always go to a customer.")
        knopf: Sprache.t("Kunden anlegen", "Add customer")
        onGewaehlt: Geschaeft.neu("kunden", 0)
    }
    Auswahl {
        id: wer
        titel: Sprache.t("Kunde", "Customer")
        hinweis: Sprache.t("Kunde wählen", "Choose a customer")
        werte: wurzel.kunden
        wahl: wurzel.b.kunde_id ?? wurzel.kunde
    }
    Feld {
        id: titel
        titel: Sprache.t("Betreff", "Subject")
        hinweis: Sprache.t("Zum Beispiel: Webseite für die neue Filiale", "For example: website for the new branch")
        text: wurzel.b.titel ?? ""
    }
    RowLayout {
        spacing: 12
        Datumsfeld {
            id: von
            visible: !wurzel.angebot
            titel: Sprache.t("Leistung am oder von", "Service on or from")
            // Neue Rechnung: das Leistungsdatum ist Pflicht, meist heute – vorgeschlagen, änderbar.
            text: wurzel.d ? Geschaeft.tag(wurzel.b.leistung_von) : Geschaeft.heute()
        }
        Datumsfeld {
            id: bis
            visible: !wurzel.angebot
            titel: Sprache.t("bis (freiwillig)", "until (optional)")
            text: Geschaeft.tag(wurzel.b.leistung_bis)
        }
        Datumsfeld {
            id: gueltig
            visible: wurzel.angebot
            titel: Sprache.t("Gültig bis (freiwillig)", "Valid until (optional)")
            text: Geschaeft.tag(wurzel.b.gueltig_bis)
        }
        Feld {
            id: ziel
            titel: Sprache.t("Zahlbar in Tagen", "Payable within days")
            text: wurzel.b.zahlungsziel ?? ""
        }
    }
    Feld {
        id: einleitung
        titel: Sprache.t("Text davor (freiwillig)", "Text before (optional)")
        mehrzeilig: true
        text: wurzel.b.einleitung ?? ""
    }
    Positionen {
        id: positionen
        Layout.fillWidth: true
        start: wurzel.d?.positionen ?? []
        kleinunternehmer: wurzel.ku
    }
    Feld {
        id: steuer
        visible: positionen.ohneSteuer || text !== ""
        titel: Sprache.t("Grund für 0 % Steuer (steht auf dem Beleg)", "Reason for 0 % tax (shown on the document)")
        hinweis: Sprache.t("Zum Beispiel: Steuerschuldnerschaft des Leistungsempfängers", "For example: reverse charge")
        text: wurzel.b.steuerhinweis ?? ""
    }
    Feld {
        id: schluss
        titel: Sprache.t("Text danach (freiwillig)", "Text after (optional)")
        mehrzeilig: true
        text: wurzel.b.schluss ?? ""
    }
}
