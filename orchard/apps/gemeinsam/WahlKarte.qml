import QtQuick
import qs.dienste
import qs.bausteine

// Große Karte für eine Wahl: Symbol, Titel, ein Satz, rechts eine kleine Marke.
Karte {
    id: wurzel

    property string symbol: ""
    property string titel: ""
    property string text: ""
    property string marke: ""
    property color markenFarbe: Optik.leise
    property bool gewaehlt: false
    signal gedrueckt

    implicitHeight: Math.max(68, inhalt.implicitHeight + 24)
    beruehrt: maus.containsMouse
    border.width: gewaehlt || activeFocus ? 2 : Optik.glas ? 1 : 0
    border.color: gewaehlt || activeFocus ? Optik.akzent : Optik.kartenLinie
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: titel + ". " + text
    Accessible.onPressAction: gedrueckt()
    Keys.onReturnPressed: gedrueckt()
    Keys.onSpacePressed: gedrueckt()
    scale: maus.pressed ? 0.985 : 1
    Behavior on scale {
        NumberAnimation {
            duration: Bewegung.effekt
        }
    }

    Rectangle {
        id: scheibe
        x: 14
        anchors.verticalCenter: parent.verticalCenter
        width: 40
        height: 40
        radius: 20
        color: wurzel.gewaehlt ? Optik.akzent : Qt.alpha(Optik.akzent, 0.16)
        Symbol {
            anchors.centerIn: parent
            name: wurzel.gewaehlt ? "check" : wurzel.symbol
            groesse: 21
            color: wurzel.gewaehlt ? Optik.aufAkzent : Optik.akzent
        }
    }
    Column {
        id: inhalt
        anchors {
            left: scheibe.right
            leftMargin: 13
            right: rechts.left
            rightMargin: 10
            verticalCenter: parent.verticalCenter
        }
        spacing: 2
        Schrift {
            width: parent.width
            text: wurzel.titel
            font.weight: Font.DemiBold
            groesse: Optik.gross + 1
            // In schmalen Flächen (Assistent am Rand) umbrechen statt „Auf diesem Comp…“.
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
        Schrift {
            width: parent.width
            visible: text !== ""
            text: wurzel.text
            leise: true
            groesse: Optik.klein + 1
            wrapMode: Text.Wrap
            elide: Text.ElideNone
        }
    }
    Row {
        id: rechts
        anchors {
            right: parent.right
            rightMargin: 12
            verticalCenter: parent.verticalCenter
        }
        spacing: 6
        Rectangle {
            anchors.verticalCenter: parent.verticalCenter
            visible: wurzel.marke !== ""
            width: markenText.implicitWidth + 14
            height: 20
            radius: 10
            color: Qt.alpha(wurzel.markenFarbe, 0.16)
            Schrift {
                id: markenText
                anchors.centerIn: parent
                text: wurzel.marke
                groesse: Optik.klein
                color: wurzel.markenFarbe
            }
        }
        Symbol {
            anchors.verticalCenter: parent.verticalCenter
            name: "chevron_right"
            color: Optik.leise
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
