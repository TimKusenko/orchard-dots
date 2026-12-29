import QtQuick
import qs.dienste
import qs.bausteine

// Seite in der Einstellungsliste: gezeichnetes Symbol auf farbiger Fläche und Name; die gewählte Seite hinterlegt.
// Beim Suchen zeigt rechts eine Zahl die Treffer auf der Seite, Seiten ohne Treffer treten zurück.
// Ein Punkt rechts heißt: auf dieser Seite ist etwas anders als vorgegeben.
Item {
    id: wurzel

    property string symbol: ""
    property string seite: "" // Kennung: gezeichnetes Symbol aus bilder/einstellungen
    property string zeichen: "" // ohne Seite: Schriftsymbol
    property color farbe: Optik.akzent
    property string text: ""
    property bool an: false
    property string kopf: "" // Überschrift eines neuen Bereichs darüber
    property int zahl: -1 // Treffer oder Anzahl rechts; -1 = keine
    property bool punkt: false // geändert
    property bool gedimmt: false // beim Suchen ohne Treffer
    signal gewaehlt

    height: 38 + oben
    readonly property int oben: kopf !== "" ? 30 : 0
    activeFocusOnTab: true
    Accessible.role: Accessible.PageTab
    Accessible.name: text + (zahl >= 0 ? " (" + zahl + ")" : "")
    Accessible.onPressAction: gewaehlt()
    Keys.onReturnPressed: gewaehlt()
    Keys.onSpacePressed: gewaehlt()

    Schrift {
        x: 10
        height: 26
        visible: wurzel.kopf !== ""
        verticalAlignment: Text.AlignBottom
        stufe: "abschnitt"
        text: wurzel.kopf
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        anchors.topMargin: 1 + wurzel.oben
        radius: height / 2
        color: wurzel.an ? Optik.beruehrt : maus.containsMouse ? Optik.erhoben : "transparent"
        Behavior on color {
            ColorAnimation {
                duration: Bewegung.effekt
            }
        }
        Fokusring {
            an: wurzel.activeFocus
            rundung: parent.radius
            abstand: 1
        }
    }
    Item {
        anchors.fill: parent
        anchors.topMargin: wurzel.oben
        opacity: wurzel.gedimmt ? 0.38 : 1
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        SeitenSymbol {
            x: 8
            y: 7
            groesse: 24
            seite: wurzel.seite
            zeichen: wurzel.zeichen
            farbe: wurzel.farbe
        }
        Schrift {
            anchors {
                left: parent.left
                leftMargin: 42
                right: rechts.left
                rightMargin: 6
                verticalCenter: parent.verticalCenter
            }
            text: wurzel.text
            font.weight: wurzel.an ? Font.DemiBold : Font.Normal
        }
        // Rechts: Trefferzahl als kleine Pille oder der Geändert-Punkt.
        Item {
            id: rechts
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            width: pille.visible ? pille.width : tupfen.visible ? tupfen.width : 0
            height: 20
            Rectangle {
                id: pille
                visible: wurzel.zahl > 0
                anchors.verticalCenter: parent.verticalCenter
                width: Math.max(20, zahlText.implicitWidth + 12)
                height: 18
                radius: 9
                color: wurzel.an ? Optik.akzent : Qt.alpha(Optik.akzent, Optik.dunkel ? 0.26 : 0.18)
                Schrift {
                    id: zahlText
                    anchors.centerIn: parent
                    stufe: "klein"
                    leise: false
                    font.weight: Font.DemiBold
                    font.features: ({ tnum: 1 })
                    color: wurzel.an ? Optik.aufAkzent : Optik.text
                    text: wurzel.zahl
                }
            }
            Rectangle {
                id: tupfen
                visible: wurzel.punkt && !pille.visible
                anchors.verticalCenter: parent.verticalCenter
                width: 7
                height: 7
                radius: 3.5
                color: Optik.akzent
            }
        }
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        anchors.topMargin: wurzel.oben
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: {
            Klang.spiele("klick");
            wurzel.gewaehlt();
        }
    }
}
