import QtQuick
import qs.dienste

// Symbol aus Material Symbols, name wie auf fonts.google.com/icons, z. B. „wifi".
Text {
    property string name: ""
    property int groesse: 18
    property bool voll: false
    text: name
    color: Optik.text
    font.family: "Material Symbols Rounded"
    font.pixelSize: groesse
    font.variableAxes: ({
            FILL: voll ? 1 : 0,
            wght: 450,
            opsz: Math.max(20, Math.min(48, groesse))
        })
    textFormat: Text.PlainText
    // Qts eigene Glättung malt bei gefüllten Symbolen Streifen, wo sich Teile überlappen.
    renderType: Text.NativeRendering
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    Accessible.ignored: true
}
