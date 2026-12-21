import QtQuick
import qs.dienste
import qs.bausteine

// Eine von mehreren Möglichkeiten als Pillen: werte = [[wert, Text], …]
Row {
    id: wurzel
    property var werte: []
    property var wert
    signal gewaehlt(var neu)
    spacing: 4
    Repeater {
        model: wurzel.werte
        Knopf {
            required property var modelData
            height: 30
            text: modelData[1]
            flach: wurzel.wert !== modelData[0]
            aktiv: wurzel.wert === modelData[0]
            Accessible.role: Accessible.RadioButton
            Accessible.checked: aktiv
            onGedrueckt: wurzel.gewaehlt(modelData[0])
        }
    }
}
