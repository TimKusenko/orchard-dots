import QtQuick
import qs.dienste
import qs.bausteine

// Seite in der Einstellungsliste: gezeichnetes Symbol auf farbiger Fläche und Name; die gewählte Seite hinterlegt.
Item {
    id: wurzel

    property string symbol: ""
    property string seite: "" // Kennung: gezeichnetes Symbol aus bilder/einstellungen
    property color farbe: Optik.akzent
    property string text: ""
    property bool an: false
    property string kopf: "" // Überschrift eines neuen Bereichs darüber
    signal gewaehlt

    height: 38 + oben
    readonly property int oben: kopf !== "" ? 30 : 0
    activeFocusOnTab: true
    Accessible.role: Accessible.PageTab
    Accessible.name: text
    Accessible.onPressAction: gewaehlt()
    Keys.onReturnPressed: gewaehlt()
    Keys.onSpacePressed: gewaehlt()

    Schrift {
        x: 10
        height: 26
        visible: wurzel.kopf !== ""
        verticalAlignment: Text.AlignBottom
        leise: true
        groesse: Optik.klein
        font.weight: Font.DemiBold
        text: wurzel.kopf
    }
    Rectangle {
        anchors.fill: parent
        anchors.margins: 1
        anchors.topMargin: 1 + wurzel.oben
        radius: height / 2
        color: wurzel.an ? Optik.beruehrt : maus.containsMouse ? Optik.erhoben : "transparent"
        border.width: wurzel.activeFocus ? 2 : 0
        border.color: Optik.akzent
        Behavior on color {
            ColorAnimation {
                duration: Bewegung.effekt
            }
        }
    }
    SeitenSymbol {
        x: 8
        y: wurzel.oben + 7
        groesse: 24
        seite: wurzel.seite
        farbe: wurzel.farbe
    }
    Schrift {
        anchors {
            left: parent.left
            leftMargin: 42
            right: parent.right
            rightMargin: 8
            verticalCenter: parent.verticalCenter
            verticalCenterOffset: wurzel.oben / 2
        }
        text: wurzel.text
        font.weight: wurzel.an ? Font.DemiBold : Font.Normal
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        anchors.topMargin: wurzel.oben
        hoverEnabled: true
        onClicked: {
            Klang.spiele("klick");
            wurzel.gewaehlt();
        }
    }
}
