import QtQuick
import qs.dienste
import qs.module.schnellzugriff

// Die wichtigsten Schalter aus dem Kontrollzentrum als Quadrate, acht Stück, soweit das Gerät sie hat.
// Nur Symbole; lange drücken oder Rechtsklick öffnet die Unterseite im Kontrollzentrum.
Item {
    id: wurzel

    readonly property var ids: ["wlan", "bluetooth", "ruhe", "nachtlicht", "dunkel", "wach", "mikrofon", "flug", "glas", "timer", "foto", "sperren"].filter(k => Katalog.da(Katalog.karte(k))).slice(0, 8)
    readonly property real feld: (width - 24 - 3 * 8) / 4
    implicitHeight: 24 + Math.ceil(ids.length / 4) * (feld + 8) - 8
    Grid {
        id: gitter
        anchors.fill: parent
        anchors.margins: 12
        columns: 4
        spacing: 8
        Repeater {
            model: wurzel.ids
            KachelKnopf {
                required property string modelData
                width: wurzel.feld
                height: wurzel.feld
                beschriftet: false
                k: Katalog.karte(modelData)
                onSeiteGewuenscht: name => Flaechen.oeffne("schnellzugriff", name)
            }
        }
    }
}
