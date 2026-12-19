import QtQuick
import qs.dienste

Text {
    property bool leise: false
    property int groesse: Optik.gross
    color: leise ? Optik.leise : Optik.text
    font.family: Optik.schrift
    font.pixelSize: groesse
    elide: Text.ElideRight
    textFormat: Text.PlainText
    verticalAlignment: Text.AlignVCenter
    renderType: Text.NativeRendering
}
