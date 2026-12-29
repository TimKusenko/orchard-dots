import QtQuick
import qs.dienste

// Tasten auf einem Raster: tasten = [[Beschriftung, Wert, Art, Symbol, Spalte, Zeile, Breite, aus], …].
// Alle Tasten sind gleich hoch; breite Tasten (die 0) werden zur Pille. leuchtWert lässt die Taste mit
// diesem Wert kurz aufleuchten, wenn er auf der Tastatur getippt wurde.
Item {
    id: feld

    property var tasten: []
    property int spalten: 4
    property int zeilen: 5
    property string leuchtWert: ""
    signal gedrueckt(string wert)

    readonly property real zelleB: width / spalten
    readonly property real zelleH: height / zeilen
    readonly property real kante: Math.max(24, Math.min(zelleH - 10, zelleB - 10, 76))

    Repeater {
        model: feld.tasten
        Taste {
            required property var modelData
            x: modelData[4] * feld.zelleB
            y: modelData[5] * feld.zelleH
            width: (modelData[6] || 1) * feld.zelleB
            height: feld.zelleH
            kante: feld.kante
            weit: (modelData[6] || 1) > 1
            text: modelData[0]
            art: modelData[2] || "zahl"
            symbol: modelData[3] || ""
            enabled: !modelData[7]
            Accessible.name: modelData[1] === "#zurueck" ? Sprache.t("Zeichen löschen", "Delete character") : modelData[0]
            leuchtet: feld.leuchtWert !== "" && feld.leuchtWert === modelData[1]
            onGedrueckt: feld.gedrueckt(modelData[1])
        }
    }
}
