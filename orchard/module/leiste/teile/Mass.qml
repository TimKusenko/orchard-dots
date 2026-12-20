import QtQuick

// Natürliche Breite eines Textes. Text.implicitWidth taugt dafür nicht: gekürzt meldet er die gekürzte Breite.
TextMetrics {
    required property Text von
    readonly property int breite: text === "" ? 0 : Math.ceil(advanceWidth) + 1
    font: von.font
    text: von.text
}
