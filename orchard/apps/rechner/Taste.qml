import QtQuick
import qs.dienste
import qs.bausteine

// Eine Taste des Rechners. art: "zahl", "zeichen" (Rechenzeichen), "gleich", "leise" (Funktionen)
Item {
    id: wurzel

    property string text: ""
    property string symbol: ""
    property string art: "zahl"
    property bool an: false
    signal gedrueckt

    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: gedrueckt()

    Rectangle {
        anchors.fill: parent
        anchors.margins: 4
        radius: Math.min(height / 2, Optik.kartenRundung + 4)
        scale: maus.pressed ? 0.94 : 1
        color: {
            if (wurzel.art === "gleich" || wurzel.an)
                return maus.containsMouse ? Qt.lighter(Optik.akzent, 1.1) : Optik.akzent;
            if (wurzel.art === "zeichen")
                return Qt.alpha(Optik.akzent, maus.containsMouse ? 0.32 : 0.2);
            if (wurzel.art === "leise")
                return maus.containsMouse ? Optik.beruehrt : "transparent";
            return maus.containsMouse ? Optik.beruehrt : Optik.erhoben;
        }
        border.width: Optik.glas && wurzel.art === "zahl" ? 1 : 0
        border.color: Optik.kartenLinie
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
            groesse: wurzel.art === "leise" ? Optik.gross + 1 : Math.max(Optik.gross + 4, Math.min(26, parent.height * 0.36))
            font.weight: wurzel.art === "zahl" ? Font.Normal : Font.DemiBold
            color: wurzel.art === "gleich" || wurzel.an ? Optik.aufAkzent : wurzel.art === "zeichen" ? Optik.akzent : Optik.text
        }
        Symbol {
            visible: wurzel.symbol !== ""
            anchors.centerIn: parent
            name: wurzel.symbol
            groesse: 22
            color: wurzel.art === "zeichen" ? Optik.akzent : Optik.text
        }
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        onClicked: {
            Klang.spiele("klick");
            wurzel.gedrueckt();
        }
    }
}
