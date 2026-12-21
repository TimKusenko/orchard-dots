import QtQuick
import qs.dienste
import qs.bausteine

// Pille mit dem Lautsprecher, auf dem es gerade klingt. Klick klappt die Liste der Ausgänge auf.
Item {
    id: wurzel

    property bool nachOben: false
    property bool offen: false
    // Der Equalizer hängt sich selbst als Filter dazwischen; er ist kein Ausgang zum Wählen.
    readonly property var ausgaenge: Ton.ausgaenge.filter(n => !String(n.name).startsWith("orchard_klang"))

    implicitWidth: pille.implicitWidth
    implicitHeight: 30
    z: offen ? 50 : 0

    Knopf {
        id: pille
        height: parent.height
        radius: height / 2
        symbol: Ton.ausgang ? Ton.geraeteSymbol(Ton.ausgang) : "volume_off"
        symbolGroesse: 16
        text: {
            const n = Ton.ausgang ? Ton.name(Ton.ausgang) : Sprache.t("Kein Ausgang", "No output");
            return n.length > 24 ? n.slice(0, 23).trim() + "…" : n;
        }
        enabled: wurzel.ausgaenge.length > 1
        opacity: 1
        aktiv: wurzel.offen
        onGedrueckt: wurzel.offen = !wurzel.offen
        Accessible.name: Sprache.t("Ausgabe: ", "Output: ") + text
    }
    Karte {
        visible: wurzel.offen
        y: wurzel.nachOben ? -height - 6 : wurzel.height + 6
        width: 260
        height: liste.height + 12
        color: Optik.dunkel ? Qt.rgba(0.12, 0.12, 0.14, 0.97) : Qt.rgba(0.98, 0.98, 0.99, 0.98)
        Column {
            id: liste
            x: 6
            y: 6
            width: parent.width - 12
            Repeater {
                model: wurzel.ausgaenge
                Knopf {
                    required property var modelData
                    width: liste.width
                    height: 36
                    flach: true
                    aktiv: modelData === Ton.ausgang
                    symbol: Ton.geraeteSymbol(modelData)
                    text: Ton.name(modelData)
                    onGedrueckt: {
                        Ton.nimm(modelData);
                        wurzel.offen = false;
                    }
                }
            }
        }
    }
}
