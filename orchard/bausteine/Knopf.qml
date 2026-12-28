import QtQuick
import qs.dienste

// Knopf mit Symbol und/oder Text. Maus, Leertaste und Enter.
Item {
    id: wurzel

    property string symbol: ""
    property string text: ""
    property bool aktiv: false
    property bool flach: false
    property color farbe: "transparent" // eigene Grundfarbe, z. B. für Löschen
    readonly property bool gefaerbt: farbe.a > 0
    // Karten sind im hellen Design schon weiß; ein weißer Knopf wäre darauf nicht zu sehen.
    readonly property color grund: Optik.dunkel ? Optik.erhoben : Qt.rgba(0, 0, 0, 0.055)
    property int symbolGroesse: 18
    property real radius: Math.min(height / 2, Optik.rundung * 0.7)
    property alias beruehrt: maus.containsMouse
    signal gedrueckt
    signal rechts

    implicitHeight: 34
    implicitWidth: inhalt.implicitWidth + (text !== "" ? 24 : 16)
    activeFocusOnTab: true
    opacity: enabled ? 1 : 0.45
    // Federn (Einstellungen → Bewegung): gibt beim Drücken nach und schnellt beim Loslassen zurück.
    scale: maus.pressed && Bewegung.federn ? 0.94 : 1
    Behavior on scale {
        NumberAnimation {
            duration: maus.pressed ? Bewegung.effekt * 0.6 : Bewegung.oeffnen * 0.8
            easing.type: Easing.BezierSpline
            easing.bezierCurve: maus.pressed ? Bewegung.weich : Bewegung.federnd
        }
    }
    Accessible.role: Accessible.Button
    Accessible.name: text !== "" ? text : symbol
    Accessible.onPressAction: wurzel.gedrueckt()
    Keys.onSpacePressed: wurzel.gedrueckt()
    Keys.onReturnPressed: wurzel.gedrueckt()
    Keys.onEnterPressed: wurzel.gedrueckt()

    // Zustände wie bei guten Desktop-Programmen: ruhend, Maus darüber (heller), gedrückt (dunkler).
    // Der Hauptknopf (aktiv) bleibt dabei in der Akzentfarbe, er reagiert nur mit der Helligkeit.
    readonly property color _ruhig: gefaerbt ? farbe : aktiv ? Optik.akzent : flach ? "transparent" : grund
    Rectangle {
        anchors.fill: parent
        radius: wurzel.radius
        color: {
            if (wurzel.gefaerbt || wurzel.aktiv)
                return maus.pressed ? Qt.darker(wurzel._ruhig, 1.1) : maus.containsMouse ? Qt.lighter(wurzel._ruhig, 1.08) : wurzel._ruhig;
            if (maus.pressed)
                return Optik.dunkel ? Qt.rgba(1, 1, 1, 0.2) : Qt.rgba(0, 0, 0, 0.15);
            return maus.containsMouse ? (Optik.dunkel ? Optik.beruehrt : Qt.rgba(0, 0, 0, 0.1)) : wurzel._ruhig;
        }
        Behavior on color {
            ColorAnimation {
                duration: Bewegung.effekt * 0.6
            }
        }
        Fokusring {
            an: wurzel.activeFocus
            rundung: wurzel.radius
        }
    }
    Row {
        id: inhalt
        anchors.centerIn: parent
        spacing: 7
        Symbol {
            visible: wurzel.symbol !== ""
            anchors.verticalCenter: parent.verticalCenter
            name: wurzel.symbol
            groesse: wurzel.symbolGroesse
            voll: wurzel.aktiv
            color: wurzel.gefaerbt ? (Optik.dunkel ? "#101114" : "#ffffff") : wurzel.aktiv ? Optik.aufAkzent : Optik.text
        }
        Schrift {
            visible: wurzel.text !== ""
            anchors.verticalCenter: parent.verticalCenter
            text: wurzel.text
            font.weight: wurzel.aktiv || wurzel.gefaerbt ? Font.DemiBold : Font.Medium
            color: wurzel.gefaerbt ? (Optik.dunkel ? "#101114" : "#ffffff") : wurzel.aktiv ? Optik.aufAkzent : Optik.text
        }
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        onClicked: e => {
            Klang.spiele("klick");
            if (e.button === Qt.RightButton)
                wurzel.rechts();
            else
                wurzel.gedrueckt();
        }
    }
}
