import QtQuick
import qs.dienste

// Eine Kachel aus dem Katalog in ihrer Größe. seiteGewuenscht: die Unterseite dahinter soll aufgehen.
Item {
    id: wurzel

    required property string kennung
    property string groesse: "klein"
    property bool senkrecht: true
    property bool beschriftet: true
    readonly property var k: Katalog.karte(kennung)
    readonly property bool da: Katalog.da(k)
    signal seiteGewuenscht(string name)

    opacity: da ? 1 : 0.4

    Loader {
        id: lader
        anchors.fill: parent
        sourceComponent: wurzel.k.art === "regler" ? regler : wurzel.k.art === "musik" ? musik : wurzel.k.art === "akku" ? akku : knopf
    }
    Component {
        id: knopf
        KachelKnopf {
            k: wurzel.k
            klein: wurzel.groesse === "klein"
            beschriftet: wurzel.beschriftet
            onSeiteGewuenscht: name => wurzel.seiteGewuenscht(name)
        }
    }
    Component {
        id: regler
        KachelRegler {
            k: wurzel.k
            senkrecht: wurzel.senkrecht
            onSeiteGewuenscht: name => wurzel.seiteGewuenscht(name)
        }
    }
    Component {
        id: musik
        KachelMusik {
            gross: wurzel.groesse === "gross"
        }
    }
    Component {
        id: akku
        KachelAkku {
            groesse: wurzel.groesse
            beschriftet: wurzel.beschriftet
            onGedrueckt: wurzel.seiteGewuenscht("energie")
        }
    }
}
