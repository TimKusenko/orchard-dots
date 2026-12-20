import QtQuick
import qs.dienste
import qs.bausteine

// Runder Knopf im Ausschalten-Menü. Mit fragt: true färbt er sich beim ersten Druck und wartet auf den zweiten.
FocusScope {
    id: taste

    property string symbol
    property string text
    property string hinweis
    property bool fragt: false
    property bool scharf: false
    property real seit: 0
    readonly property bool gemeint: maus.containsMouse || activeFocus
    signal bestaetigt

    width: 104
    height: 124
    activeFocusOnTab: true
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.description: hinweis
    Accessible.onPressAction: druecke()

    function druecke() {
        if (fragt && !scharf) {
            scharf = true;
            seit = Date.now();
            return;
        }
        // Ein Doppelklick ist keine Bestätigung.
        if (scharf && Date.now() - seit < 400)
            return;
        scharf = false;
        bestaetigt();
    }
    onActiveFocusChanged: if (!activeFocus)
        scharf = false
    Keys.onPressed: e => {
        if (e.key === Qt.Key_Return || e.key === Qt.Key_Enter || e.key === Qt.Key_Space) {
            // Eine gehaltene Taste zählt nicht als zweiter Druck.
            if (!e.isAutoRepeat)
                druecke();
            e.accepted = true;
        } else if (e.key === Qt.Key_Right || e.key === Qt.Key_Left) {
            nextItemInFocusChain(e.key === Qt.Key_Right).forceActiveFocus();
            e.accepted = true;
        }
    }
    Timer {
        interval: 4000
        running: taste.scharf
        onTriggered: taste.scharf = false
    }

    Rectangle {
        id: kreis
        anchors.horizontalCenter: parent.horizontalCenter
        width: 88
        height: 88
        radius: 44
        scale: maus.pressed ? 0.94 : taste.gemeint || taste.scharf ? 1.05 : 1
        color: taste.scharf ? Optik.warnung : taste.gemeint ? Optik.akzent : Optik.erhoben
        border.width: 1
        border.color: Optik.kartenLinie
        Behavior on scale {
            NumberAnimation {
                duration: Bewegung.oeffnen * 0.6
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.federnd
            }
        }
        Behavior on color {
            ColorAnimation {
                duration: Bewegung.effekt
            }
        }
        Symbol {
            anchors.centerIn: parent
            name: taste.symbol
            groesse: 36
            voll: taste.gemeint || taste.scharf
            color: taste.scharf ? "#ffffff" : taste.gemeint ? Optik.aufAkzent : Optik.text
        }
    }
    Schrift {
        anchors.top: kreis.bottom
        anchors.topMargin: 12
        anchors.horizontalCenter: parent.horizontalCenter
        text: taste.text
        font.weight: taste.gemeint || taste.scharf ? Font.DemiBold : Font.Medium
        color: taste.scharf ? Optik.warnung : Optik.text
    }
    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        // Die Farbe folgt der Maus, nicht zwei Knöpfen zugleich.
        onEntered: taste.forceActiveFocus()
        onClicked: {
            Klang.spiele("klick");
            taste.druecke();
        }
    }
}
