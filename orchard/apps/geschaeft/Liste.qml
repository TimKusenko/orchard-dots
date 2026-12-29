import QtQuick
import QtQuick.Controls
import qs.dienste
import qs.bausteine
import qs.apps.gemeinsam as Gemeinsam

// Seite mit Überschrift, Filter und einer langen Liste.
Item {
    id: wurzel

    property alias titel: kopf.titel
    property alias aktionen: kopf.aktionen
    property alias model: liste.model
    property alias delegate: liste.delegate
    property alias kopfzeile: liste.header // z. B. eine Zusammenfassung über der Liste
    property string leer: ""
    property string leerSymbol: "inbox" // Bild im leeren Zustand
    property bool geladen: true
    property var filter: [] // [[wert, de, en], …]
    property string wahl: filter.length > 0 ? filter[0][0] : ""
    property string unten: ""
    property string leerKnopf: "" // Knopf im leeren Zustand, z. B. „Neue Rechnung"
    signal leerGewaehlt

    anchors.fill: parent

    // Filter links, Aktionen rechts in derselben Zeile: oben bleibt keine leere Reihe.
    Kopf {
        id: kopf
        anchors.right: parent.right
        anchors.rightMargin: 24
        y: 0
        width: Math.min(parent.width - 48, _breite() + 24) // so breit, dass Kopf nicht auf „eng" umschaltet
    }
    Flow {
        id: reihe
        anchors {
            top: parent.top
            left: parent.left
            right: kopf.left
            leftMargin: 24
            rightMargin: 12
        }
        spacing: 6
        Repeater {
            model: wurzel.filter
            Knopf {
                required property var modelData
                text: Sprache.t(modelData[1], modelData[2])
                aktiv: wurzel.wahl === modelData[0]
                onGedrueckt: wurzel.wahl = modelData[0]
            }
        }
    }
    ListView {
        id: liste
        anchors {
            top: reihe.height > kopf.height ? reihe.bottom : kopf.bottom
            left: parent.left
            right: parent.right
            bottom: fuss.top
            margins: 24
            topMargin: 14
            bottomMargin: 10
        }
        clip: true
        spacing: 6
        boundsBehavior: Flickable.StopAtBounds
        ScrollBar.vertical: ScrollBar {}
    }
    Schrift {
        id: fuss
        x: 24
        width: parent.width - 48
        anchors.bottom: parent.bottom
        anchors.bottomMargin: text !== "" ? 14 : 0
        height: text !== "" ? Optik.klein + 6 : 0 // fest: implicitHeight hinge über die Breite an sich selbst
        text: wurzel.unten
        stufe: "klein"
        horizontalAlignment: Text.AlignRight
    }
    Gemeinsam.Leer {
        // Kurze Sätze („Noch keine Kunden.") stehen als Titel, lange Erklärungen als Text darunter.
        readonly property bool kurz: wurzel.leer.length <= 40
        anchors.centerIn: liste
        visible: wurzel.geladen && liste.count === 0
        symbol: wurzel.leerSymbol
        titel: kurz ? wurzel.leer.replace(/\.$/, "") : ""
        text: kurz ? "" : wurzel.leer
        knopf: wurzel.leerKnopf
        knopfSymbol: "add"
        onGedrueckt: wurzel.leerGewaehlt()
    }
}
