import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste

// Fenster eines Orchard-Programms: links Seiten, rechts Inhalt. Schließen beendet das Programm.
// Ein zweiter Aufruf (orchard-app) landet über gerufen(argument) im laufenden Fenster.
FloatingWindow {
    id: fenster

    property string titel: ""
    property var seiten: []
    property string seite: seiten.length > 0 ? seiten[0].id : ""
    property alias unten: fuss.data // fester Teil unter den Seiten
    default property alias inhalt: halter.data
    readonly property string argument: Quickshell.env("ORCHARD_ARGUMENT") || ""
    readonly property var bild: Bild // lädt die Akzentfarbe aus dem Hintergrundbild
    signal gerufen(string arg)

    title: titel
    implicitWidth: 1040
    implicitHeight: 680
    minimumSize: Qt.size(640, 420)
    color: "transparent"
    onVisibleChanged: if (!visible)
        Qt.quit()

    IpcHandler {
        target: "fenster"
        function zeige(arg: string): void {
            fenster.gerufen(arg);
        }
    }

    FensterGrund {
        anchors.fill: parent
    }
    Karte {
        id: rand
        visible: fenster.seiten.length > 0
        x: visible ? 10 : 0
        y: 10
        width: visible ? 208 : 0
        height: parent.height - 20
        radius: Optik.kartenRundung + 2
        Schrift {
            id: kopf
            x: 20
            y: 18
            width: parent.width - 40
            text: fenster.titel
            groesse: Optik.gross + 5
            font.weight: Font.Bold
        }
        ListView {
            anchors {
                top: kopf.bottom
                left: parent.left
                right: parent.right
                bottom: fuss.top
                topMargin: 12
                leftMargin: 8
                rightMargin: 8
            }
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            model: fenster.seiten
            delegate: Reiter {
                required property var modelData
                width: ListView.view.width
                symbol: modelData.symbol
                text: Sprache.t(modelData.de, modelData.en)
                zusatz: modelData.zusatz ?? ""
                an: fenster.seite === modelData.id
                onGewaehlt: fenster.seite = modelData.id
            }
        }
        Item {
            id: fuss
            anchors {
                left: parent.left
                right: parent.right
                bottom: parent.bottom
                margins: 10
            }
            height: childrenRect.height
        }
    }
    Item {
        id: halter
        anchors {
            left: rand.right
            right: parent.right
            top: parent.top
            bottom: parent.bottom
        }
    }
}
