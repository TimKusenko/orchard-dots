import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Netto, Steuer je Satz, Gesamtbetrag.
Abschnitt {
    id: wurzel
    property var s: null
    property bool kleinunternehmer: false
    Paar {
        links: Sprache.t("Nettobetrag", "Net amount")
        wert: wurzel.s && !wurzel.kleinunternehmer ? Geschaeft.geld(wurzel.s.netto_cent) : ""
    }
    Repeater {
        model: wurzel.s && !wurzel.kleinunternehmer ? wurzel.s.saetze.filter(s => s.satz > 0 || s.netto_cent !== 0) : []
        Paar {
            required property var modelData
            links: Sprache.t("Umsatzsteuer %1 % auf %2", "VAT %1 % on %2").arg(modelData.satz).arg(Geschaeft.geld(modelData.netto_cent))
            wert: Geschaeft.geld(modelData.steuer_cent)
        }
    }
    Paar {
        stark: true
        links: Sprache.t("Gesamtbetrag", "Total")
        wert: wurzel.s ? Geschaeft.geld(wurzel.s.brutto_cent) : ""
    }
    Schrift {
        Layout.fillWidth: true
        visible: wurzel.kleinunternehmer
        text: Sprache.t("Ohne Umsatzsteuer nach § 19 UStG, der Hinweis steht automatisch auf dem Beleg.", "Without VAT under § 19 UStG; the note is added to the document automatically.")
        leise: true
        groesse: Optik.klein
        wrapMode: Text.Wrap
    }
}
