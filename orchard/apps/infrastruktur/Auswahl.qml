import QtQuick
import qs.bausteine

// Eine von mehreren Möglichkeiten: werte = [[wert, Text, Symbol?], …]
Flow {
    id: wurzel
    property var werte: []
    property var wert
    signal gewaehlt(var neu)
    spacing: 6
    Repeater {
        model: wurzel.werte
        Knopf {
            required property var modelData
            text: modelData[1]
            symbol: modelData[2] ?? ""
            aktiv: wurzel.wert === modelData[0]
            Accessible.role: Accessible.RadioButton
            Accessible.checked: aktiv
            onGedrueckt: wurzel.gewaehlt(modelData[0])
        }
    }
}
