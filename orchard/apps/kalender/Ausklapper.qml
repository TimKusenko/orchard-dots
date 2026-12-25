import QtQuick
import qs.dienste
import qs.bausteine

// Auswahl, die eine kurze Liste aufklappt: werte = [[wert, de, en, farbe?], …]. Die Liste liegt über allem im Fenster.
Item {
    id: wurzel

    property var werte: []
    property var wert
    property Item ebene: null // wo die Liste schwebt (sonst über dem Fenster-Inhalt)
    signal gewaehlt(var wert)
    readonly property var aktuell: werte.find(w => w[0] === wert) ?? null

    implicitWidth: 200
    implicitHeight: 34

    Rectangle {
        anchors.fill: parent
        radius: Math.min(height / 2, 12)
        color: maus.containsMouse ? Optik.beruehrt : Optik.erhoben
        border.width: wurzel.activeFocus ? 2 : 1
        border.color: wurzel.activeFocus ? Optik.akzent : Optik.linie
    }
    Rectangle {
        id: punkt
        visible: (wurzel.aktuell?.[3] ?? "") !== ""
        x: 12
        width: 10
        height: 10
        radius: 5
        anchors.verticalCenter: parent.verticalCenter
        color: wurzel.aktuell?.[3] ?? "transparent"
    }
    Schrift {
        anchors {
            left: punkt.visible ? punkt.right : parent.left
            leftMargin: punkt.visible ? 8 : 12
            right: pfeil.left
            verticalCenter: parent.verticalCenter
        }
        text: wurzel.aktuell ? Sprache.t(wurzel.aktuell[1], wurzel.aktuell[2]) : ""
    }
    Symbol {
        id: pfeil
        anchors.right: parent.right
        anchors.rightMargin: 8
        anchors.verticalCenter: parent.verticalCenter
        name: "unfold_more"
        groesse: 16
        color: Optik.leise
    }
    activeFocusOnTab: true
    Keys.onSpacePressed: oeffne()
    Keys.onReturnPressed: oeffne()
    MouseArea {
        id: maus
        anchors.fill: parent
        hoverEnabled: true
        onClicked: wurzel.oeffne()
    }
    function oeffne() {
        const e = ebene ?? wurzel.Window.contentItem;
        liste.parent = e;
        const p = wurzel.mapToItem(e, 0, wurzel.height + 4);
        liste.x = Math.min(p.x, e.width - liste.width - 8);
        liste.y = p.y + liste.height > e.height - 8 ? Math.max(8, p.y - wurzel.height - 8 - liste.height) : p.y;
        liste.visible = true;
        liste.forceActiveFocus();
    }

    Rectangle {
        id: liste
        visible: false
        z: 1000
        width: Math.max(wurzel.width, 180)
        height: Math.min(320, spalte.implicitHeight + 12)
        radius: 12
        color: Optik.dunkel ? "#2a2c33" : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        Keys.onEscapePressed: visible = false
        onActiveFocusChanged: if (!activeFocus)
            visible = false
        Flickable {
            anchors.fill: parent
            anchors.margins: 6
            contentHeight: spalte.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: spalte
                width: parent.width
                Repeater {
                    model: wurzel.werte
                    Rectangle {
                        id: z
                        required property var modelData
                        width: spalte.width
                        height: 30
                        radius: 8
                        color: zm.containsMouse ? Optik.akzent : "transparent"
                        Symbol {
                            x: 6
                            anchors.verticalCenter: parent.verticalCenter
                            name: "check"
                            groesse: 15
                            visible: z.modelData[0] === wurzel.wert
                            color: zm.containsMouse ? Optik.aufAkzent : Optik.text
                        }
                        Rectangle {
                            visible: (z.modelData[3] ?? "") !== ""
                            x: 26
                            width: 10
                            height: 10
                            radius: 5
                            anchors.verticalCenter: parent.verticalCenter
                            color: z.modelData[3] ?? "transparent"
                        }
                        Schrift {
                            x: (z.modelData[3] ?? "") !== "" ? 42 : 26
                            width: parent.width - x - 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: Sprache.t(z.modelData[1], z.modelData[2])
                            color: zm.containsMouse ? Optik.aufAkzent : Optik.text
                        }
                        MouseArea {
                            id: zm
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: {
                                liste.visible = false;
                                wurzel.gewaehlt(z.modelData[0]);
                            }
                        }
                    }
                }
            }
        }
    }
}
