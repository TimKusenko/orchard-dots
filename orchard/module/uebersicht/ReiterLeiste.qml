import QtQuick
import qs.dienste
import qs.bausteine

// Reiter oben: Symbol über Wort, darunter gleitet der Akzentstrich. Das Mausrad wechselt.
Item {
    id: wurzel

    property var reiter: []
    property int stelle: 0
    readonly property real teil: width / Math.max(1, reiter.length)
    signal gewaehlt(string id)
    signal weiter(int schritt)

    Rectangle {
        anchors.bottom: parent.bottom
        width: parent.width
        height: 1
        color: Optik.linie
    }
    Repeater {
        id: knoepfe
        model: wurzel.reiter
        Item {
            id: knopf
            required property var modelData
            required property int index
            readonly property bool an: index === wurzel.stelle
            readonly property real wortBreite: wort.implicitWidth
            x: index * wurzel.teil
            width: wurzel.teil
            height: wurzel.height
            activeFocusOnTab: true
            Accessible.role: Accessible.PageTab
            Accessible.name: modelData.text
            Accessible.onPressAction: wurzel.gewaehlt(modelData.id)
            Keys.onSpacePressed: wurzel.gewaehlt(modelData.id)
            Keys.onReturnPressed: wurzel.gewaehlt(modelData.id)

            Rectangle {
                anchors.fill: parent
                anchors.margins: 5
                anchors.bottomMargin: 7
                radius: Math.min(height / 2, Optik.kartenRundung)
                color: Optik.beruehrt
                opacity: maus.containsMouse && !knopf.an ? 0.7 : 0
                border.width: knopf.activeFocus ? 2 : 0
                border.color: Optik.akzent
                Behavior on opacity {
                    NumberAnimation {
                        duration: Bewegung.effekt
                    }
                }
            }
            Symbol {
                anchors.horizontalCenter: parent.horizontalCenter
                y: 9
                name: knopf.modelData.symbol
                groesse: 21
                voll: knopf.an
                color: knopf.an ? Optik.akzent : Optik.text
            }
            Schrift {
                id: wort
                anchors.horizontalCenter: parent.horizontalCenter
                y: 32
                text: knopf.modelData.text
                groesse: Optik.klein + 1
                font.weight: knopf.an ? Font.DemiBold : Font.Normal
                color: knopf.an ? Optik.akzent : Optik.leise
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
    Rectangle {
        readonly property real ziel: (knoepfe.count > 0 ? knoepfe.itemAt(wurzel.stelle)?.wortBreite ?? 40 : 40) + 14
        anchors.bottom: parent.bottom
        x: (wurzel.stelle + 0.5) * wurzel.teil - width / 2
        width: ziel
        height: 3
        topLeftRadius: 3
        topRightRadius: 3
        color: Optik.akzent
        Behavior on x {
            NumberAnimation {
                duration: Bewegung.oeffnen
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.weich
            }
        }
        Behavior on width {
            NumberAnimation {
                duration: Bewegung.oeffnen
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.weich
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
