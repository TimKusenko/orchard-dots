import QtQuick
import qs.dienste
import qs.bausteine

// Eine runde Taste wie beim Taschenrechner. art: "zahl" (Ziffern), "leise" (Funktionen wie C, %, sin),
// "zeichen" (Rechenzeichen) und "gleich". Ziffern liegen auf einer ruhigen Fläche, Funktionen etwas
// kräftiger, Rechenzeichen voll in der Akzentfarbe. Alle Farben kommen aus Optik.
Item {
    id: wurzel

    property string text: ""
    property string symbol: ""
    property string art: "zahl"
    property bool an: false
    signal gedrueckt

    readonly property bool akzent: art === "zeichen" || art === "gleich" || an
    readonly property color grund: akzent ? Optik.akzent : Qt.alpha(Optik.text, art === "leise" ? (Optik.dunkel ? 0.24 : 0.15) : (Optik.dunkel ? 0.12 : 0.065))
    readonly property color schrift: akzent ? Optik.aufAkzent : Optik.text

    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: gedrueckt()

    Rectangle {
        id: knopf
        anchors.centerIn: parent
        // Rund, solange die Zelle etwa quadratisch ist; sonst eine Pille.
        height: Math.max(24, Math.min(parent.height - 10, parent.width - 10, 76))
        width: Math.max(height, Math.min(parent.width - 10, height * 1.25))
        radius: height / 2
        scale: maus.pressed ? 0.93 : 1
        color: maus.pressed ? Qt.tint(wurzel.grund, Qt.alpha(Optik.text, 0.18)) : maus.containsMouse ? Qt.tint(wurzel.grund, Qt.alpha(Optik.text, 0.08)) : wurzel.grund
        Behavior on scale {
            NumberAnimation {
                duration: Bewegung.effekt
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.weich
            }
        }
        Behavior on color {
            ColorAnimation {
                duration: Bewegung.effekt
            }
        }
        Schrift {
            visible: wurzel.symbol === ""
            anchors.centerIn: parent
            text: wurzel.text
            groesse: wurzel.art === "leise" && wurzel.text.length > 1 ? Math.max(Optik.klein + 1, Math.min(18, knopf.height * 0.27)) : Math.max(Optik.gross + 4, Math.min(30, knopf.height * 0.4))
            font.weight: wurzel.akzent ? Font.DemiBold : Font.Normal
            color: wurzel.schrift
        }
        Symbol {
            visible: wurzel.symbol !== ""
            anchors.centerIn: parent
            name: wurzel.symbol
            groesse: Math.max(18, Math.min(26, knopf.height * 0.36))
            color: wurzel.schrift
        }
    }
    MouseArea {
        id: maus
        anchors.fill: knopf
        hoverEnabled: true
        onClicked: {
            Klang.spiele("klick");
            wurzel.gedrueckt();
        }
    }
}
