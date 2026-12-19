import QtQuick
import qs.dienste
import qs.bausteine

Item {
    Row {
        anchors.centerIn: parent
        spacing: 14
        Symbol {
            anchors.verticalCenter: parent.verticalCenter
            name: Akku.da ? Akku.symbol : "power"
            groesse: 42
            voll: true
            color: Akku.knapp ? Optik.warnung : Optik.text
        }
        Column {
            anchors.verticalCenter: parent.verticalCenter
            Schrift {
                text: Akku.da ? Akku.prozent + " %" : Sprache.t("Netzbetrieb", "Plugged in")
                groesse: Akku.da ? 30 : Optik.gross + 2
                font.weight: Font.Bold
            }
            Schrift {
                visible: Akku.da
                text: Akku.rest !== "" ? (Akku.laedt ? Sprache.t("voll in ", "full in ") : Sprache.t("noch ", "")) + Akku.rest + (Akku.laedt || Sprache.deutsch ? "" : " left") : Akku.laedt ? Sprache.t("lädt", "charging") : ""
                leise: true
            }
        }
    }
}
