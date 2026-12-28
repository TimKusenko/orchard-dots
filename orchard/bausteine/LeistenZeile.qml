import QtQuick
import qs.dienste

// Zeile der Seitenleiste im Programmrahmen: 36 px hoch, Pille (Rundung folgt Einstellungen → Rundung, 4–12 px).
// Gewählt: leise Akzentfläche, Symbol in Akzentfarbe, Text halbfett. Maus darüber: ein Hauch Fläche,
// gedrückt etwas mehr – die Farben gleiten kurz, damit das Wandern durch die Liste ruhig wirkt.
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
        radius: Math.max(4, Math.min(12, Math.round(Optik.rundung * 0.35)))
        color: wurzel.an ? Qt.alpha(Optik.akzent, Optik.dunkel ? 0.24 : 0.16) : maus.pressed ? (Optik.dunkel ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.1)) : maus.containsMouse ? (Optik.dunkel ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05)) : "transparent"
        Behavior on color {
            ColorAnimation {
                duration: Bewegung.effekt * 0.6
            }
        }
        Fokusring {
            an: wurzel.activeFocus
            rundung: parent.radius
            abstand: 0
        }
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
