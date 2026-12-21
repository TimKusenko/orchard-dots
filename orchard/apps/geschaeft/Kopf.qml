import QtQuick
import qs.dienste
import qs.bausteine

// Überschrift einer Seite mit Zurück-Knopf und Aktionen. Passt es nicht in eine Zeile, rutschen die Aktionen darunter.
// Oberste Seiten (ohne Zurück) zeigen keinen eigenen Titel: der steht schon in der Werkzeugleiste des Fensters.
Item {
    id: wurzel

    property string titel: ""
    property bool zurueck: false
    default property alias aktionen: reihe.data
    readonly property bool eng: (mitTitel ? titelZeile.implicitWidth : 0) + _breite() + 24 > width
    signal zurueckGewaehlt

    function _breite() {
        let b = 0;
        for (const k of reihe.children)
            if (k.visible)
                b += k.implicitWidth + reihe.spacing;
        return b;
    }
    readonly property bool mitTitel: zurueck
    implicitHeight: !mitTitel && _breite() === 0 ? 0 : eng && reihe.height > 0 ? 44 + reihe.height : 36

    Row {
        id: titelZeile
        height: 36
        spacing: 8
        Knopf {
            visible: wurzel.zurueck
            symbol: "arrow_back"
            flach: true
            anchors.verticalCenter: parent.verticalCenter
            onGedrueckt: wurzel.zurueckGewaehlt()
            Accessible.name: Sprache.t("Zurück", "Back")
        }
        Schrift {
            visible: wurzel.mitTitel
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, wurzel.width - (wurzel.zurueck ? 46 : 0))
            text: wurzel.titel
            groesse: Optik.gross + 9
            font.weight: Font.Bold
        }
    }
    Flow {
        id: reihe
        y: wurzel.eng ? 44 : 1
        width: wurzel.eng ? wurzel.width : Math.min(wurzel.width, wurzel._breite())
        x: wurzel.eng ? 0 : wurzel.width - width + spacing
        spacing: 8
    }
}
