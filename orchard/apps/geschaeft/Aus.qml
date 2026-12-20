import QtQuick
import qs.dienste
import qs.bausteine

// Solange „Geschäft" aus ist: was es kann und ein Knopf zum Einschalten.
Item {
    Column {
        anchors.centerIn: parent
        width: Math.min(460, parent.width - 48)
        spacing: 14
        Symbol {
            anchors.horizontalCenter: parent.horizontalCenter
            name: "storefront"
            groesse: 52
            color: Optik.akzent
        }
        Schrift {
            width: parent.width
            text: Sprache.t("Geschäft ist ausgeschaltet", "Business is turned off")
            groesse: Optik.gross + 8
            font.weight: Font.Bold
            horizontalAlignment: Text.AlignHCenter
            wrapMode: Text.Wrap
        }
        Schrift {
            width: parent.width
            text: Sprache.t("Für Selbstständige und kleine Firmen in Deutschland: Kunden, Angebote und Rechnungen als PDF, Ausgaben mit Belegen und die Wartung von Servern und Kundenseiten.\n\nAlles bleibt auf diesem Gerät. Es wird nichts von selbst verschickt, ausgestellt oder aktualisiert. Das Programm ersetzt keine Steuerberatung.", "For freelancers and small companies in Germany: customers, quotes and invoices as PDF, expenses with receipts, and maintenance of servers and customer sites.\n\nEverything stays on this device. Nothing is sent, issued or updated by itself. It does not replace tax advice.")
            wrapMode: Text.Wrap
            horizontalAlignment: Text.AlignHCenter
            leise: true
        }
        Knopf {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Sprache.t("Einschalten", "Turn on")
            aktiv: true
            onGedrueckt: Einstellungen.setze("geschaeft.an", true)
        }
    }
}
