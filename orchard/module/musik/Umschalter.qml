import QtQuick
import qs.dienste
import qs.bausteine

// Pille mit mehreren Wahlen; die gewählte trägt den Akzent, er gleitet beim Wechsel.
Rectangle {
    id: wurzel

    property var wahlen: [] // [{ id, text, symbol }]
    property string wahl: ""
    signal gewaehlt(string id)
    readonly property int stelle: Math.max(0, wahlen.findIndex(w => w.id === wahl))

    implicitWidth: reihe.implicitWidth + 8
    implicitHeight: 34
    radius: height / 2
    color: Optik.dunkel ? Qt.rgba(0, 0, 0, 0.22) : Qt.rgba(0, 0, 0, 0.06)
    Accessible.role: Accessible.PageTabList

    Rectangle {
        readonly property Item ziel: reihe.children[wurzel.stelle] ?? null
        x: 4 + (ziel?.x ?? 0)
        y: 4
        width: ziel?.width ?? 0
        height: parent.height - 8
        radius: height / 2
        color: Optik.akzent
        Behavior on x {
            NumberAnimation {
                duration: Bewegung.effekt * 1.4
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.weich
            }
        }
        Behavior on width {
            NumberAnimation {
                duration: Bewegung.effekt * 1.4
            }
        }
    }
    Row {
        id: reihe
        x: 4
        y: 4
        height: parent.height - 8
        Repeater {
            model: wurzel.wahlen
            Item {
                id: teil
                required property var modelData
                required property int index
                readonly property bool an: index === wurzel.stelle
                width: inhalt.implicitWidth + 26
                height: reihe.height
                activeFocusOnTab: true
                Accessible.role: Accessible.PageTab
                Accessible.name: modelData.text
                Keys.onSpacePressed: wurzel.gewaehlt(modelData.id)
                Keys.onReturnPressed: wurzel.gewaehlt(modelData.id)
                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: !teil.an && maus.containsMouse ? Optik.beruehrt : "transparent"
                    border.width: teil.activeFocus ? 2 : 0
                    border.color: Optik.text
                }
                Row {
                    id: inhalt
                    anchors.centerIn: parent
                    spacing: 6
                    Symbol {
                        visible: (teil.modelData.symbol ?? "") !== ""
                        anchors.verticalCenter: parent.verticalCenter
                        name: teil.modelData.symbol ?? ""
                        groesse: 17
                        voll: teil.an
                        color: teil.an ? Optik.aufAkzent : Optik.text
                    }
                    Schrift {
                        anchors.verticalCenter: parent.verticalCenter
                        text: teil.modelData.text
                        font.weight: teil.an ? Font.DemiBold : Font.Normal
                        color: teil.an ? Optik.aufAkzent : Optik.text
                    }
                }
                MouseArea {
                    id: maus
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        Klang.spiele("klick");
                        wurzel.gewaehlt(teil.modelData.id);
                    }
                }
            }
        }
    }
}
