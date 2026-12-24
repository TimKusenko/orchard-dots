import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Zeigt einmal, wie Öffnen und Schließen mit dem gewählten Stil aussehen. Läuft nur auf Knopfdruck
// oder direkt nach einem Wechsel, nie dauernd.
RowLayout {
    id: wurzel
    spacing: 16

    property bool offen: true
    function spiele() {
        offen = false;
        wieder.restart();
    }
    Connections {
        target: Bewegung
        function onStilChanged() {
            wurzel.spiele();
        }
    }
    Timer {
        id: wieder
        interval: Bewegung.schliessen + 250
        onTriggered: wurzel.offen = true
    }

    Rectangle {
        Layout.preferredWidth: 220
        Layout.preferredHeight: 96
        radius: Math.max(8, Optik.kartenRundung - 4)
        color: "transparent"
        border.width: 1
        border.color: Optik.linie
        clip: true
        Rectangle {
            id: probe
            width: 150
            height: 58
            x: (parent.width - width) / 2
            y: wurzel.offen ? (parent.height - height) / 2 : parent.height
            radius: Math.max(8, Optik.kartenRundung - 6)
            color: Optik.akzent
            opacity: wurzel.offen ? 1 : 0
            scale: wurzel.offen ? 1 : 0.86
            Behavior on y {
                NumberAnimation {
                    duration: wurzel.offen ? Bewegung.oeffnen : Bewegung.schliessen
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: wurzel.offen ? Bewegung.federnd : Bewegung.ruhig
                }
            }
            Behavior on scale {
                NumberAnimation {
                    duration: wurzel.offen ? Bewegung.oeffnen : Bewegung.schliessen
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: wurzel.offen ? Bewegung.federnd : Bewegung.ruhig
                }
            }
            Behavior on opacity {
                NumberAnimation {
                    duration: Bewegung.effekt
                }
            }
            Column {
                anchors.centerIn: parent
                spacing: 6
                Rectangle {
                    width: 96
                    height: 8
                    radius: 4
                    color: Optik.aufAkzent
                    opacity: 0.85
                }
                Rectangle {
                    width: 64
                    height: 8
                    radius: 4
                    color: Optik.aufAkzent
                    opacity: 0.5
                }
            }
        }
    }
    ColumnLayout {
        Layout.fillWidth: true
        spacing: 8
        Schrift {
            Layout.fillWidth: true
            wrapMode: Text.Wrap
            leise: true
            groesse: Optik.klein
            text: Sprache.t("Öffnen dauert jetzt ", "Opening now takes ") + Bewegung.oeffnen + " ms, " + Sprache.t("Schließen ", "closing ") + Bewegung.schliessen + " ms."
        }
        Knopf {
            symbol: "play_arrow"
            text: Sprache.t("Noch einmal zeigen", "Show again")
            onGedrueckt: wurzel.spiele()
        }
    }
}
