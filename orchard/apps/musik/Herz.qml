import QtQuick
import qs.dienste
import qs.bausteine

// Favorit an/aus.
Item {
    id: wurzel

    property string ziel: ""
    property bool an: false
    property int groesse: 18
    // Gleich nach dem Tippen zeigt das Herz den neuen Stand, bis die Daten nachkommen (bei Spotify dauert das einen Moment).
    // Kommt nichts (Fehler), gilt nach kurzer Zeit wieder der gemeldete Stand.
    property int _getippt: -1
    readonly property bool zeigt: _getippt >= 0 ? _getippt === 1 : an
    onAnChanged: _getippt = -1
    onZielChanged: _getippt = -1
    Timer {
        id: nachsehen
        interval: 8000
        onTriggered: wurzel._getippt = -1
    }

    implicitWidth: groesse + 14
    implicitHeight: groesse + 14
    activeFocusOnTab: true
    Accessible.role: Accessible.CheckBox
    Accessible.name: Sprache.t("Favorit", "Favourite")
    Accessible.checked: zeigt
    Keys.onSpacePressed: umschalten()
    function umschalten() {
        const neu = !zeigt;
        Klang.spiele(neu ? "an" : "aus");
        Bibliothek.tue("favorit", { id: ziel, an: neu });
        _getippt = neu === an ? -1 : (neu ? 1 : 0);
        nachsehen.restart();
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
        voll: wurzel.zeigt
        groesse: wurzel.groesse
        color: wurzel.zeigt ? Optik.akzent : Optik.text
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
