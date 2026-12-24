import QtQuick
import qs.dienste

// Symbol aus Material Symbols, name wie auf fonts.google.com/icons, z. B. „wifi".
// Ein Satz für die ganze Oberfläche: gleiche Strichstärke überall (Einstellungen → Symbole),
// gefüllt heißt „an“ oder „wichtig“ (voll), sonst Umriss – außer der Nutzer will alles gefüllt oder alles Umriss.
Text {
    property string name: ""
    property int groesse: 18
    property bool voll: false
    readonly property string _stil: Einstellungen.wert("optik.symbolStil", "umriss")
    readonly property int _staerke: ({
            duenn: 300,
            normal: 450,
            kraeftig: 600
        })[Einstellungen.wert("optik.symbolStaerke", "normal")] ?? 450
    text: name
    color: Optik.text
    font.family: "Material Symbols Rounded"
    font.pixelSize: groesse
    font.variableAxes: ({
            FILL: _stil === "gefuellt" || (voll && _stil !== "linie") ? 1 : 0,
            wght: _staerke,
            // Helle Striche auf dunklem Grund wirken dicker: dort etwas zurücknehmen, damit hell und dunkel gleich wirken.
            GRAD: Optik.dunkel ? -25 : 0,
            opsz: Math.max(20, Math.min(48, groesse))
        })
    textFormat: Text.PlainText
    // Qts eigene Glättung malt bei gefüllten Symbolen Streifen, wo sich Teile überlappen.
    renderType: Text.NativeRendering
    horizontalAlignment: Text.AlignHCenter
    verticalAlignment: Text.AlignVCenter
    Accessible.ignored: true
}
