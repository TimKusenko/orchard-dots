import QtQuick
import qs.dienste

// Zeile der Seitenleiste im Programmrahmen: 36 px hoch, Pille mit Radius 8.
// Gewählt: leise Akzentfläche, Symbol in Akzentfarbe, Text halbfett.
Item {
    id: wurzel

    property string symbol: ""
    property string text: ""
    property string zusatz: ""
    property bool an: false
    property alias beruehrt: maus.containsMouse
    signal gewaehlt
    signal rechts(real x, real y)

    implicitHeight: 36
    height: implicitHeight
    activeFocusOnTab: true
    Accessible.role: Accessible.PageTab
    Accessible.name: text
    Accessible.onPressAction: wurzel.gewaehlt()
    Keys.onReturnPressed: wurzel.gewaehlt()
    Keys.onSpacePressed: wurzel.gewaehlt()

    Rectangle {
        anchors.fill: parent
        radius: 8
        color: wurzel.an ? Qt.alpha(Optik.akzent, Optik.dunkel ? 0.26 : 0.18) : maus.containsMouse ? Optik.beruehrt : "transparent"
        border.width: wurzel.activeFocus ? 2 : 0
        border.color: Optik.akzent
    }
    Symbol {
        id: bild
        x: 10
        anchors.verticalCenter: parent.verticalCenter
        visible: wurzel.symbol !== ""
        name: wurzel.symbol
        voll: wurzel.an
        color: wurzel.an ? Optik.akzent : Optik.text
    }
    Schrift {
        anchors {
            left: bild.visible ? bild.right : parent.left
            right: neben.left
            leftMargin: 10
            rightMargin: 6
            verticalCenter: parent.verticalCenter
        }
        text: wurzel.text
        font.weight: wurzel.an ? Font.DemiBold : Font.Normal
    }
    Schrift {
        id: neben
        anchors {
            right: parent.right
            rightMargin: 10
            verticalCenter: parent.verticalCenter
        }
        visible: wurzel.zusatz !== "!"
        text: wurzel.zusatz
        groesse: Optik.klein
        leise: true
    }
    Rectangle {
        // „!" heißt: hier stimmt etwas nicht – ein roter Punkt statt eines winzigen Zeichens.
        visible: wurzel.zusatz === "!"
        anchors.right: parent.right
        anchors.rightMargin: 12
        anchors.verticalCenter: parent.verticalCenter
        width: 8
        height: 8
        radius: 4
        color: Optik.warnung
        Accessible.name: Sprache.t("Hier stimmt etwas nicht", "Something needs attention")
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: e => {
            if (e.button === Qt.RightButton) {
                wurzel.rechts(e.x, e.y);
                return;
            }
            Klang.spiele("klick");
            wurzel.gewaehlt();
        }
    }
}
