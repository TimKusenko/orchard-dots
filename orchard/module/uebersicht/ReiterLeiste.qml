import QtQuick
import qs.dienste
import qs.bausteine

// Reiter oben als ein Segment: eine Pille gleitet hinter den gewählten Reiter, unter der Maus nur ein Hauch.
// Das Mausrad wechselt.
Item {
    id: wurzel

    property var reiter: []
    property int stelle: 0
    readonly property real teil: (width - 8) / Math.max(1, reiter.length)
    signal gewaehlt(string id)
    signal weiter(int schritt)

    // Spur
    Rectangle {
        anchors.fill: parent
        radius: height / 2
        color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.05)
        border.width: 1
        border.color: Optik.kartenLinie
    }
    // Gewählt
    Rectangle {
        x: 4 + wurzel.stelle * wurzel.teil
        y: 4
        width: wurzel.teil
        height: parent.height - 8
        radius: height / 2
        color: Qt.alpha(Optik.akzent, Optik.dunkel ? 0.24 : 0.18)
        Behavior on x {
            NumberAnimation {
                duration: Bewegung.oeffnen
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.weich
            }
        }
    }
    Repeater {
        model: wurzel.reiter
        Item {
            id: knopf
            required property var modelData
            required property int index
            readonly property bool an: index === wurzel.stelle
            x: 4 + index * wurzel.teil
            y: 4
            width: wurzel.teil
            height: wurzel.height - 8
            activeFocusOnTab: true
            Accessible.role: Accessible.PageTab
            Accessible.name: modelData.text
            Accessible.onPressAction: wurzel.gewaehlt(modelData.id)
            Keys.onSpacePressed: wurzel.gewaehlt(modelData.id)
            Keys.onReturnPressed: wurzel.gewaehlt(modelData.id)

            Rectangle {
                anchors.fill: parent
                radius: height / 2
                color: Optik.dunkel ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.05)
                opacity: maus.containsMouse && !knopf.an ? 1 : 0
                border.width: knopf.activeFocus ? 2 : 0
                border.color: Optik.akzent
                Behavior on opacity {
                    NumberAnimation {
                        duration: Bewegung.effekt
                    }
                }
            }
            Row {
                anchors.centerIn: parent
                spacing: 7
                Symbol {
                    anchors.verticalCenter: parent.verticalCenter
                    name: knopf.modelData.symbol
                    groesse: 17
                    voll: knopf.an
                    color: knopf.an ? Optik.akzent : Optik.leise
                }
                Schrift {
                    anchors.verticalCenter: parent.verticalCenter
                    text: knopf.modelData.text
                    groesse: Optik.gross
                    font.weight: knopf.an ? Font.DemiBold : Font.Normal
                    color: knopf.an ? Optik.text : Optik.leise
                }
            }
            MouseArea {
                id: maus
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: {
                    Klang.spiele("klick");
                    wurzel.gewaehlt(knopf.modelData.id);
                }
            }
        }
    }
    WheelHandler {
        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
        property real rest: 0
        onWheel: e => {
            // Touchpads schicken viele kleine Stücke; 120 ist eine Raste am Mausrad.
            rest += e.angleDelta.y !== 0 ? e.angleDelta.y : e.angleDelta.x;
            if (Math.abs(rest) < 120)
                return;
            wurzel.weiter(rest > 0 ? -1 : 1);
            rest = 0;
        }
    }
}
