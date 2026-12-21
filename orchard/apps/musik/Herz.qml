import QtQuick
import qs.dienste
import qs.bausteine

// Favorit an/aus.
Item {
    id: wurzel

    property string ziel: ""
    property bool an: false
    property int groesse: 18

    implicitWidth: groesse + 14
    implicitHeight: groesse + 14
    activeFocusOnTab: true
    Accessible.role: Accessible.CheckBox
    Accessible.name: Sprache.t("Favorit", "Favourite")
    Accessible.checked: an
    Keys.onSpacePressed: umschalten()
    function umschalten() {
        Klang.spiele(an ? "aus" : "an");
        Bibliothek.tue("favorit", { id: ziel, an: !an });
    }

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: maus.containsMouse ? Optik.beruehrt : "transparent"
        border.width: wurzel.activeFocus ? 2 : 0
        border.color: Optik.akzent
    }
    Symbol {
        anchors.centerIn: parent
        name: "favorite"
        voll: wurzel.an
        groesse: wurzel.groesse
        color: wurzel.an ? Optik.akzent : Optik.text
        scale: maus.pressed ? 0.85 : 1
        Behavior on scale {
            NumberAnimation {
                duration: Bewegung.effekt
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.federnd
            }
        }
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        onClicked: wurzel.umschalten()
    }
}
