import QtQuick
import Quickshell
import qs.dienste

Text {
    property bool leise: false
    property int groesse: Optik.gross
    color: leise ? Optik.leise : Optik.text
    // Große Titel in der Überschriften-Schrift (Einstellungen → Schrift).
    font.family: groesse >= Math.max(18, Optik.gross + 5) ? Optik.schriftKopf : Optik.schrift
    font.pixelSize: groesse
    elide: Text.ElideRight
    textFormat: Text.PlainText
    verticalAlignment: Text.AlignVCenter
    // Vergrößerte Fenster brauchen Umrisse, sonst wird die Schrift unscharf.
    renderType: QsWindow.window?.skaliert ? Text.CurveRendering : Text.NativeRendering
}
