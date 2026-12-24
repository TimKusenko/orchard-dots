import QtQuick
import qs.dienste
import qs.bausteine

// Seite in der Einstellungsliste: ruhiges Symbol und Name; die gewählte Seite in der Akzentfarbe.
Item {
    id: wurzel

    property string symbol: ""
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
    Symbol {
        x: 9
        y: wurzel.oben + 6
        width: 24
        height: 26
        name: wurzel.symbol
        groesse: 20
        voll: wurzel.an
        color: wurzel.an ? Optik.akzent : Optik.text
        opacity: wurzel.an ? 1 : 0.72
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
