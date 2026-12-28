import QtQuick
import qs.dienste

// Die Seiten des Monitors. Nur die gezeigte Seite lebt; im Hintergrund wird nichts gemessen.
Item {
    id: wurzel

    property string seite: "leistung"
    property bool sichtbar: true
    property string filter: "" // Suche aus der Werkzeugleiste
    readonly property alias messung: messung_

    Messung {
        id: messung_
        sichtbar: wurzel.sichtbar && wurzel.seite !== "autostart" && wurzel.seite !== "fehler"
        leistungZeigen: wurzel.seite === "leistung"
    }
    Loader {
        anchors.fill: parent
        focus: true
        sourceComponent: wurzel.seite === "programme" ? laufend : wurzel.seite === "autostart" ? autostart : wurzel.seite === "fehler" ? fehler : leistung
    }
    Component {
        id: leistung
        Leistung {
            messung: wurzel.messung
        }
    }
    Component {
        id: laufend
        Laufend {
            messung: wurzel.messung
            filter: wurzel.filter
        }
    }
    Component {
        id: autostart
        Autostart {}
    }
    Component {
        id: fehler
        Fehler {}
    }
}
