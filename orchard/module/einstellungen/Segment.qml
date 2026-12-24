import QtQuick
import qs.dienste
import qs.bausteine

// Wenige kurze Möglichkeiten in einem gemeinsamen Rahmen; die Wahl gleitet hinüber.
// werte: [[wert, de, en], …]
Rectangle {
    id: wurzel

    property var werte: []
    property var wert
    signal gewaehlt(var neu)

    readonly property int index: werte.findIndex(w => w[0] === wert)
    readonly property real feld: {
        let m = 0;
        for (let i = 0; i < masse.count; i++)
            m = Math.max(m, masse.itemAt(i)?.implicitWidth ?? 0);
        return Math.ceil(m) + 28;
    }

    implicitHeight: 34
    implicitWidth: werte.length * feld + 4
    radius: Math.min(height / 2, Optik.rundung * 0.7)
    color: Optik.dunkel ? Optik.erhoben : Qt.rgba(0, 0, 0, 0.055)
    Accessible.role: Accessible.PageTabList

    // Unsichtbar: misst, wie breit jede Beschriftung ist, damit alle Felder gleich breit sind.
    Repeater {
        id: masse
        model: wurzel.werte
        Schrift {
            required property var modelData
            visible: false
            font.weight: Font.DemiBold
            text: Sprache.t(modelData[1], modelData[2])
        }
    }
    Rectangle {
        visible: wurzel.index >= 0
        x: 2 + wurzel.index * wurzel.feld
        y: 2
        width: wurzel.feld
        height: parent.height - 4
        radius: wurzel.radius - 2
        color: Optik.akzent
        Behavior on x {
            NumberAnimation {
                duration: Bewegung.effekt + 60
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.federnd
            }
        }
    }
    Row {
        x: 2
        y: 2
        Repeater {
            model: wurzel.werte
            Item {
                id: teil
                required property var modelData
                required property int index
                readonly property bool an: index === wurzel.index
                width: wurzel.feld
                height: wurzel.height - 4
                activeFocusOnTab: true
                Accessible.role: Accessible.PageTab
                Accessible.name: Sprache.t(modelData[1], modelData[2])
                Accessible.checked: an
                Keys.onSpacePressed: wurzel.gewaehlt(modelData[0])
                Keys.onReturnPressed: wurzel.gewaehlt(modelData[0])
                Rectangle {
                    anchors.fill: parent
                    radius: wurzel.radius - 2
                    color: !teil.an && tMaus.containsMouse ? Optik.beruehrt : "transparent"
                    border.width: teil.activeFocus ? 2 : 0
                    border.color: teil.an ? Optik.text : Optik.akzent
                }
                Schrift {
                    anchors.centerIn: parent
                    text: Sprache.t(teil.modelData[1], teil.modelData[2])
                    color: teil.an ? Optik.aufAkzent : Optik.text
                    font.weight: teil.an ? Font.DemiBold : Font.Normal
                }
                MouseArea {
                    id: tMaus
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Klang.spiele("klick");
                        wurzel.gewaehlt(teil.modelData[0]);
                    }
                }
            }
        }
    }
}
