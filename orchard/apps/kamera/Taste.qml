import QtQuick
import qs.dienste
import qs.bausteine

// Runde Taste der Kamera-Werkzeugleiste (immer auf dunklem Grund): Symbol, optional ein kurzer Text daneben
// („3 s“, „720p“), Hinweis mit Tastenkürzel beim Darüberfahren, Tastatur (Tab, Leertaste, Enter) mit Fokusring.
Item {
    id: taste

    property string symbol: ""
    property string text: ""
    property string name: ""
    property string kuerzel: ""
    property bool hervor: false
    signal gedrueckt

    implicitWidth: text === "" ? 38 : inhalt.implicitWidth + 24
    implicitHeight: 38
    opacity: enabled ? 1 : 0.4
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: name
    Accessible.onPressAction: tu()
    // Mit Tastaturfokus gehören Leertaste und Enter der Taste, nicht dem Auslöser.
    Keys.onShortcutOverride: e => e.accepted = e.key === Qt.Key_Space || e.key === Qt.Key_Return || e.key === Qt.Key_Enter
    Keys.onSpacePressed: tu()
    Keys.onReturnPressed: tu()
    Keys.onEnterPressed: tu()
    function tu() {
        Klang.spiele("klick");
        gedrueckt();
    }

    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: tm.pressed ? Qt.rgba(1, 1, 1, 0.26) : tm.containsMouse ? Qt.rgba(1, 1, 1, 0.16) : taste.hervor ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.001)
        Behavior on color {
            ColorAnimation {
                duration: Bewegung.effekt * 0.6
            }
        }
        Fokusring {
            an: taste.activeFocus
            rundung: parent.radius
        }
    }
    Row {
        id: inhalt
        anchors.centerIn: parent
        spacing: 5
        Symbol {
            anchors.verticalCenter: parent.verticalCenter
            name: taste.symbol
            voll: taste.hervor
            groesse: 21
            color: taste.hervor ? Optik.akzent : "#ffffff"
        }
        Schrift {
            visible: taste.text !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: taste.text
            stufe: "klein"
            font.weight: Font.DemiBold
            font.features: { "tnum": 1 }
            color: taste.hervor ? Optik.akzent : "#ffffff"
        }
    }
    // Hinweis unter der Taste
    Rectangle {
        visible: tm.containsMouse && !tm.pressed
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: parent.bottom
        anchors.topMargin: 6
        width: hinweis.implicitWidth + 18
        height: 26
        radius: 8
        color: Qt.rgba(0, 0, 0, 0.82)
        z: 5
        Schrift {
            id: hinweis
            anchors.centerIn: parent
            text: taste.kuerzel === "" ? taste.name : taste.name + "  ·  " + taste.kuerzel
            stufe: "klein"
            color: "#ffffff"
        }
    }
    MouseArea {
        id: tm
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: taste.tu()
    }
}
