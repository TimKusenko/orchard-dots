import QtQuick
import qs.dienste

// Eine Kachel aus dem Katalog in ihrer Größe. seiteGewuenscht: die Unterseite dahinter soll aufgehen.
// Geht sie auf diesem Gerät nicht, steht sie gedämpft und ohne Wirkung da (kein Loch im Raster).
Item {
    id: wurzel

    required property string kennung
    property string groesse: "klein"
    property bool bearbeiten: false
    readonly property var k: Katalog.karte(kennung)
    readonly property bool da: Katalog.da(k) && (k.art !== "musik" || Medien.da)
    signal seiteGewuenscht(string name)

    opacity: da ? 1 : 0.45
    Behavior on opacity {
        NumberAnimation {
            duration: Bewegung.effekt
        }
    }

    Loader {
        id: lader
        anchors.fill: parent
        enabled: !wurzel.bearbeiten && wurzel.da
        sourceComponent: wurzel.k.art === "regler" ? regler : wurzel.k.art === "musik" ? musik : wurzel.k.art === "akku" ? akku : knopf
    }
    Component {
        id: knopf
        KachelKnopf {
            k: wurzel.k
            klein: wurzel.groesse === "klein"
            beschriftet: Einstellungen.wert("schnellzugriff.beschriftung", true)
            onSeiteGewuenscht: name => wurzel.seiteGewuenscht(name)
        }
    }
    Component {
        id: regler
        KachelRegler {
            k: wurzel.k
            onSeiteGewuenscht: name => wurzel.seiteGewuenscht(name)
        }
    }
    Component {
        id: musik
        KachelMusik {}
    }
    Component {
        id: akku
        KachelAkku {
            groesse: wurzel.groesse
            beschriftet: Einstellungen.wert("schnellzugriff.beschriftung", true)
            onGedrueckt: wurzel.seiteGewuenscht("energie")
        }
    }
}
