import QtQuick
import qs.dienste
import qs.module.schnellzugriff

// Die wichtigsten Schalter aus dem Kontrollzentrum, acht Stück, soweit das Gerät sie hat.
Item {
    id: wurzel

    readonly property var ids: ["wlan", "bluetooth", "ruhe", "nachtlicht", "dunkel", "wach", "mikrofon", "flug", "glas", "timer", "foto", "sperren"].filter(k => Katalog.da(Katalog.karte(k))).slice(0, 8)
    implicitHeight: 152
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
                width: (gitter.width - 24) / 4
                height: 60
                k: Katalog.karte(modelData)
                onSeiteGewuenscht: name => Flaechen.oeffne("schnellzugriff", name)
            }
        }
    }
}
