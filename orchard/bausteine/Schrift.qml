import QtQuick
import Quickshell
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
    // Vergrößerte Fenster brauchen Umrisse, sonst wird die Schrift unscharf.
    renderType: QsWindow.window?.skaliert ? Text.CurveRendering : Text.NativeRendering
}
