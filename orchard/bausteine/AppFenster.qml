import QtQuick
import Quickshell
import Quickshell.Io
import qs.dienste

// Gemeinsamer Rahmen aller Orchard-Programme:
// links eine schwebende, leicht durchscheinende Seitenleiste (220 px), rechts eine deckende Inhaltsfläche
// mit Werkzeugleiste (52 px: Titel links, Aktionen und Suche rechts). Der Inhalt beginnt direkt unter
// der Werkzeugleiste neben der Leiste; Seiten halten selbst `rand` (24 px) Abstand.
// Schließen beendet das Programm. Ein zweiter Aufruf (orchard-app) landet über gerufen(argument) im laufenden Fenster.
FloatingWindow {
    id: fenster

    property string titel: ""
    property var seiten: []
    property string seite: seiten.length > 0 ? seiten[0].id : ""
    property alias unten: fuss.data // fester Teil unter den Seiten
    default property alias inhalt: halter.data
    // Eigene Seitenleiste (Orte, Gespräche, Notizen …) statt der Seitenliste.
    property bool eigeneLeiste: false
    property alias leiste: eigen.data
    // Während einer Einrichtung: ohne Leiste, ein Schritt nach dem anderen.
    property bool leisteAus: false
    readonly property bool mitLeiste: !leisteAus && (seiten.length > 0 || eigeneLeiste)
    // Schmales Fenster: die Leiste schwebt über dem Inhalt, statt ihn zu schieben.
    property bool leisteUeber: false
    readonly property int leisteBreite: Rahmen.leiste_
    readonly property int rand: Rahmen.rand
    // Werkzeugleiste
    property bool werkzeugleiste: true
    property string seitenTitel: {
        for (const s of seiten)
            if (s.id === seite)
                return Sprache.t(s.de, s.en);
        return seiten.length > 0 ? "" : titel;
    }
    property alias links: linksReihe.data // vor dem Titel, z. B. Zurück
    property alias aktionen: rechtsReihe.data // vor der Suche
    property bool suche: false
    property string suchHinweis: Sprache.t("Suchen", "Search")
    property alias suchfeld: suchFeld
    property alias suchText: suchFeld.text
    readonly property alias inhaltsFlaeche: flaeche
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

    // Deckender Grund: ruhiger Text, egal welches Bild dahinter liegt. Kein Rand – den zeichnet,
    // wenn überhaupt, der Fenstermanager.
    Rectangle {
        anchors.fill: parent
        color: Qt.alpha(Rahmen.inhalt, Optik.stufe === "schlicht" ? 1 : 0.98)
    }

    // Seitenleiste
    Item {
        id: rand_
        visible: fenster.mitLeiste
        z: fenster.leisteUeber ? 60 : 0
        x: 8
        y: 8
        width: visible ? fenster.leisteBreite : 0
        height: parent.height - 16
        LeistenGrund {
            anchors.fill: parent
            ortX: rand_.x
            ortY: rand_.y
            schirmB: fenster.width
            schirmH: fenster.height
        }
        Schrift {
            id: kopf
            visible: !fenster.eigeneLeiste
            x: 20
            y: 16
            width: parent.width - 40
            height: 28
            text: fenster.titel
            groesse: Optik.gross + 7
            font.weight: Font.Bold
        }
        ListView {
            visible: !fenster.eigeneLeiste
            anchors {
                top: kopf.bottom
                left: parent.left
                right: parent.right
                bottom: fuss.top
                topMargin: 14
                leftMargin: 10
                rightMargin: 10
                bottomMargin: 8
            }
            clip: true
            spacing: 2
            boundsBehavior: Flickable.StopAtBounds
            model: fenster.eigeneLeiste ? [] : fenster.seiten
            delegate: LeistenZeile {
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
            id: eigen
            anchors.fill: parent
            visible: fenster.eigeneLeiste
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

    // Inhaltsfläche mit Werkzeugleiste
    Item {
        id: flaeche
        anchors {
            left: fenster.mitLeiste && !fenster.leisteUeber ? rand_.right : parent.left
            right: parent.right
            top: parent.top
            bottom: parent.bottom
        }
        Item {
            id: werkzeug
            visible: fenster.werkzeugleiste
            width: parent.width
            height: visible ? Rahmen.werkzeug : 0
            Row {
                id: linksReihe
                x: fenster.rand - (children.length > 0 ? 8 : 0)
                anchors.verticalCenter: parent.verticalCenter
                spacing: 4
            }
            Schrift {
                anchors {
                    left: linksReihe.right
                    leftMargin: linksReihe.width > 0 ? 6 : 0
                    right: rechtsReihe.left
                    rightMargin: 12
                    verticalCenter: parent.verticalCenter
                }
                text: fenster.seitenTitel
                groesse: Optik.gross + 4
                font.weight: Font.Bold
            }
            Row {
                id: rechtsReihe
                anchors {
                    right: suchFeld.visible ? suchFeld.left : parent.right
                    rightMargin: suchFeld.visible ? 8 : 16
                    verticalCenter: parent.verticalCenter
                }
                spacing: 6
            }
            Suchfeld {
                id: suchFeld
                visible: fenster.suche
                anchors {
                    right: parent.right
                    rightMargin: 16
                    verticalCenter: parent.verticalCenter
                }
                width: Math.max(140, Math.min(220, werkzeug.width * 0.3))
                height: 32
                hinweis: fenster.suchHinweis
                feld.Keys.onEscapePressed: text = ""
            }
        }
        Item {
            id: halter
            anchors {
                left: parent.left
                right: parent.right
                top: werkzeug.bottom
                bottom: parent.bottom
            }
        }
    }
}
