import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Zeile in einer Liste: Symbol im Kreis, Name, darunter Kleines, rechts Platz für Eigenes.
Item {
    id: wurzel

    property string symbol
    property string text
    property string zeile: ""
    property bool an: false
    property bool ruht: false // gerade nicht anklickbar
    default property alias rechts: ende.data
    signal gewaehlt

    Layout.fillWidth: true
    implicitHeight: 52
    activeFocusOnTab: !ruht
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: wurzel.gewaehlt()
    Keys.onReturnPressed: ruht || gewaehlt()
    Keys.onSpacePressed: ruht || gewaehlt()

    Karte {
        anchors.fill: parent
        radius: Math.min(height / 2, Optik.kartenRundung)
        beruehrt: maus.containsMouse && !wurzel.ruht
        border.width: wurzel.activeFocus ? 2 : Optik.glas ? 1 : 0
        border.color: wurzel.activeFocus ? Optik.akzent : Optik.kartenLinie
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        enabled: !wurzel.ruht
        onClicked: {
            Klang.spiele("klick");
            wurzel.gewaehlt();
        }
    }
    Rectangle {
        id: kreis
        x: 9
        anchors.verticalCenter: parent.verticalCenter
        width: 34
        height: 34
        radius: 17
        color: wurzel.an ? Optik.akzent : Optik.beruehrt
        Symbol {
            anchors.centerIn: parent
            name: wurzel.symbol
            voll: wurzel.an
            color: wurzel.an ? Optik.aufAkzent : Optik.text
        }
    }
    Column {
        anchors {
            left: kreis.right
            right: ende.left
            leftMargin: 10
            rightMargin: 8
            verticalCenter: parent.verticalCenter
        }
        Schrift {
            width: parent.width
            text: wurzel.text
            font.weight: wurzel.an ? Font.DemiBold : Font.Normal
        }
        Schrift {
            width: parent.width
            visible: text !== ""
            text: wurzel.zeile
            leise: true
            groesse: Optik.klein
        }
    }
    Row {
        id: ende
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        spacing: 6
    }
}
