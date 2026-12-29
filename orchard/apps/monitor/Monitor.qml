import QtQuick
import qs.dienste

// Die Seiten des Monitors. Nur die gezeigte Seite lebt; im Hintergrund wird nichts gemessen.
Item {
    id: wurzel

    property string seite: "leistung"
    property bool sichtbar: true
    property string filter: "" // Suche aus der Werkzeugleiste
    readonly property alias messung: messung_
    signal zeige(string seite) // eine Seite bittet um eine andere (z. B. Leistung → Speicher)

    Messung {
        id: messung_
        sichtbar: wurzel.sichtbar && wurzel.seite !== "autostart" && wurzel.seite !== "fehler"
        leistungZeigen: wurzel.seite === "leistung"
    }
    Loader {
        anchors.fill: parent
        focus: true
        sourceComponent: wurzel.seite === "programme" ? laufend : wurzel.seite === "speicher" ? speicher : wurzel.seite === "autostart" ? autostart : wurzel.seite === "fehler" ? fehler : leistung
    }
    Component {
        id: leistung
        Leistung {
            messung: wurzel.messung
            onZeige: s => wurzel.zeige(s)
        }
    }
    Component {
        id: speicher
        SpeicherSeite {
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
