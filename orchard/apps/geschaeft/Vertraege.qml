import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Wiederkehrende Rechnungen. Sie erzeugen nur Entwürfe.
Item {
    id: wurzel

    property bool form: false
    property var v: null
    property var vertraege: []
    property var kunden: []
    property bool geladen: false
    property bool ku: false

    function zeige(id) {
        form = false;
        lade();
    }
    function lade() {
        Geschaeft.hole("vertraege", {}, o => {
            wurzel.vertraege = o.vertraege;
            wurzel.geladen = true;
        });
        Geschaeft.hole("kunden", { alle: true }, o => wurzel.kunden = o.kunden);
        Geschaeft.hole("firma", {}, o => wurzel.ku = o.firma.kleinunternehmer);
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
        visible: !wurzel.form
        titel: Sprache.t("Wiederkehrend", "Recurring")
        geladen: wurzel.geladen
        leerSymbol: "event_repeat"
        leer: Sprache.t("Für Wartungsverträge und andere feste Beträge: Ist eine Rechnung fällig, legt Orchard beim Öffnen einen Entwurf an. Ausstellen musst du ihn selbst.", "For maintenance contracts and other fixed amounts: when an invoice is due, Orchard creates a draft on opening. You issue it yourself.")
        aktionen: Knopf {
            symbol: "add"
            text: Sprache.t("Neuer Vertrag", "New contract")
            aktiv: true
            onGedrueckt: {
                wurzel.v = null;
                wurzel.form = true;
            }
        }
        model: wurzel.vertraege
        delegate: Zeile {
            required property var modelData
            width: ListView.view.width
            symbol: modelData.aktiv ? "event_repeat" : "pause_circle"
            titel: modelData.kunde
            text: [modelData.titel, !modelData.aktiv ? Sprache.t("pausiert", "paused") : modelData.beendet ? Sprache.t("beendet", "ended") : Sprache.t("nächste Rechnung am ", "next invoice on ") + Geschaeft.tag(modelData.naechste)].filter(t => t !== "").join(" · ")
            wert: Geschaeft.geld(modelData.brutto_cent)
            neben: modelData.monate === 1 ? Sprache.t("jeden Monat", "every month") : Sprache.t("alle %1 Monate", "every %1 months").arg(modelData.monate)
            onGewaehlt: {
                wurzel.v = modelData;
                wurzel.form = true;
            }
        }
    }
    Loader {
        anchors.fill: parent
        active: wurzel.form
        sourceComponent: Blatt {
            id: blatt
            readonly property var v: wurzel.v ?? ({})
            titel: wurzel.v ? Sprache.t("Vertrag", "Contract") : Sprache.t("Neuer Vertrag", "New contract")
            zurueck: true
            onZurueckGewaehlt: wurzel.form = false
            aktionen: [
                Knopf {
                    visible: wurzel.v !== null
                    symbol: "delete"
                    Accessible.name: Sprache.t("Vertrag löschen", "Delete contract")
                    onGedrueckt: Geschaeft.frage(Sprache.t("Vertrag löschen?", "Delete contract?"), Sprache.t("Es entstehen keine neuen Entwürfe mehr. Vorhandene Rechnungen bleiben.", "No new drafts will be created. Existing invoices stay."), Sprache.t("Löschen", "Delete"), true, () => Geschaeft.tue("vertrag-loeschen", { id: blatt.v.id }, () => wurzel.form = false))
                },
                Knopf {
                    text: Sprache.t("Speichern", "Save")
                    aktiv: true
                    enabled: !Geschaeft.schreibt && wer.wahl > 0
                    onGedrueckt: Geschaeft.tue("vertrag-speichern", {
                        vertrag: { id: blatt.v.id ?? null, kunde_id: wer.wahl, titel: titel.text, monate: monate.text, naechste: naechste.text, ende: ende.text, aktiv: aktiv.an, steuerhinweis: steuer.text, positionen: positionen.werte() }
                    }, () => {
                        wurzel.form = false;
                        Geschaeft.tue("vertraege-entwerfen", {});
                    })
                }
            ]
            Auswahl {
                id: wer
                titel: Sprache.t("Kunde", "Customer")
                hinweis: Sprache.t("Kunde wählen", "Choose a customer")
                werte: wurzel.kunden
                wahl: blatt.v.kunde_id ?? 0
            }
            Feld {
                id: titel
                titel: Sprache.t("Betreff der Rechnung", "Invoice subject")
                text: blatt.v.titel ?? ""
            }
            RowLayout {
                spacing: 12
                Feld {
                    id: naechste
                    titel: Sprache.t("Nächste Rechnung am", "Next invoice on")
                    hinweis: Sprache.t("TT.MM.JJJJ", "DD.MM.YYYY")
                    text: Geschaeft.tag(blatt.v.naechste)
                }
                Feld {
                    id: monate
                    titel: Sprache.t("Alle … Monate", "Every … months")
                    text: blatt.v.monate ?? "1"
                }
                Feld {
                    id: ende
                    titel: Sprache.t("Ende (freiwillig)", "End (optional)")
                    hinweis: Sprache.t("TT.MM.JJJJ", "DD.MM.YYYY")
                    text: Geschaeft.tag(blatt.v.ende)
                }
            }
            RowLayout {
                Schrift {
                    Layout.fillWidth: true
                    text: Sprache.t("Aktiv", "Active")
                }
                Schalter {
                    id: aktiv
                    an: blatt.v.aktiv !== 0
                    name: Sprache.t("Aktiv", "Active")
                    onUmgeschaltet: neu => an = neu
                }
            }
            Positionen {
                id: positionen
                Layout.fillWidth: true
                start: blatt.v.positionen ?? []
                kleinunternehmer: wurzel.ku
            }
            Feld {
                id: steuer
                visible: positionen.ohneSteuer || text !== ""
                titel: Sprache.t("Grund für 0 % Steuer (steht auf dem Beleg)", "Reason for 0 % tax (shown on the document)")
                text: blatt.v.steuerhinweis ?? ""
            }
        }
    }
}
