import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import qs.dienste

Baustein {
    id: wurzel

    klickbar: false
    da: SystemTray.items.values.length > 0
    wunsch: reihe.width + 8 + 2 * luft
    mindest: wunsch

    Row {
        id: reihe
        anchors.centerIn: parent
        Repeater {
            model: SystemTray.items
            Item {
                id: gast
                required property var modelData
                width: wurzel.symbolGroesse + 9
                height: wurzel.hoehe
                Accessible.role: Accessible.Button
                Accessible.name: modelData.title || modelData.id
                Rectangle {
                    anchors.centerIn: parent
                    width: wurzel.symbolGroesse + 7
                    height: width
                    radius: width / 2
                    color: maus.containsMouse ? wurzel.leiste.beruehrt : "transparent"
                }
                Image {
                    anchors.centerIn: parent
                    width: wurzel.symbolGroesse - 1
                    height: width
                    sourceSize: Qt.size(width * 2, width * 2)
                    source: gast.modelData.icon
                    asynchronous: true
                }
                MouseArea {
                    id: maus
                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                    onClicked: e => {
                        const m = gast.modelData;
                        if (e.button === Qt.MiddleButton)
                            m.secondaryActivate();
                        else if ((e.button === Qt.RightButton || m.onlyMenu) && m.hasMenu)
                            wurzel.leiste.info.zeigeMenue(gast, m.menu);
                        else
                            m.activate();
                    }
                    onWheel: e => gast.modelData.scroll(e.angleDelta.y, false)
                }
            }
        }
    }
}
