import QtQuick
import qs.dienste
import qs.bausteine

// Zustände zusammen in einem Knopf.
Baustein {
    id: wurzel

    info: "Ton"
    offen: Flaechen.offen === "schnellzugriff"
    wunsch: zustand.width + 2 * polster
    mindest: wunsch
    onGedrueckt: leiste.geh("schnellzugriff")
    onMittig: Ton.stummUm()
    onGedreht: n => Ton.setze(Ton.laut + n * 0.05)

    Row {
        id: zustand
        anchors.centerIn: parent
        spacing: 9
        Repeater {
            model: [Mitteilungen.ruhe ? "do_not_disturb_on" : "", Ton.da ? Ton.symbol : "", Netz.symbol, Akku.da ? Akku.symbol : ""].filter(s => s !== "")
            Symbol {
                required property string modelData
                anchors.verticalCenter: parent.verticalCenter
                name: modelData
                groesse: wurzel.symbolGroesse
                voll: modelData.startsWith("battery")
                color: voll && Akku.knapp ? Optik.warnung : wurzel.leiste.text
            }
        }
        Schrift {
            anchors.verticalCenter: parent.verticalCenter
            visible: Akku.da && wurzel.leiste.beschriftung
            text: Akku.prozent + " %"
            color: wurzel.leiste.text
            groesse: Optik.klein + 1
            font.weight: Font.DemiBold
        }
    }
}
