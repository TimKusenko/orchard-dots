import QtQuick
import qs.dienste
import qs.bausteine

// Menü an der Maus: zeige(item, x, y, [{symbol, text, tun, gefahr}, null, …]); null ist ein Strich.
FocusScope {
    id: wurzel

    property var punkte: []
    property int stelle: -1
    property Item _vorher: null

    anchors.fill: parent
    visible: false
    z: 90

    function zeige(von, x, y, liste) {
        const p = von.mapToItem(wurzel, x, y);
        punkte = liste.filter(p => p === null || !p.aus);
        stelle = -1;
        _vorher = wurzel.Window.activeFocusItem;
        kasten.x = Math.max(8, Math.min(p.x, width - kasten.width - 8));
        kasten.y = Math.max(8, Math.min(p.y, height - kasten.height - 8));
        visible = true;
        forceActiveFocus();
    }
    function zu() {
        visible = false;
        _vorher?.forceActiveFocus();
    }
    function los(p) {
        zu();
        p.tun();
    }
    Keys.onPressed: e => {
        e.accepted = true;
        let i = stelle;
        if (e.key === Qt.Key_Escape)
            zu();
        else if (e.key === Qt.Key_Down || e.key === Qt.Key_Up) {
            do
                i = (i + (e.key === Qt.Key_Down ? 1 : -1) + punkte.length) % punkte.length;
            while (punkte[i] === null);
            stelle = i;
        } else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && punkte[stelle])
            los(punkte[stelle]);
    }
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: wurzel.zu()
        onWheel: wurzel.zu()
    }
    Rectangle {
        id: kasten
        width: 250
        height: spalte.height + 12
        radius: Math.min(16, Optik.rundung)
        color: Optik.dunkel ? "#25272d" : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        Column {
            id: spalte
            x: 6
            y: 6
            width: parent.width - 12
            Repeater {
                model: wurzel.punkte
                Item {
                    id: zeile
                    required property var modelData
                    required property int index
                    width: spalte.width
                    height: modelData === null ? 9 : 34
                    Rectangle {
                        visible: zeile.modelData === null
                        anchors.centerIn: parent
                        width: parent.width - 16
                        height: 1
                        color: Optik.linie
                    }
                    Rectangle {
                        visible: zeile.modelData !== null && wurzel.stelle === zeile.index
                        anchors.fill: parent
                        radius: 10
                        color: Optik.beruehrt
                    }
                    Symbol {
                        x: 10
                        anchors.verticalCenter: parent.verticalCenter
                        name: zeile.modelData?.symbol ?? ""
                        color: zeile.modelData?.gefahr ? Optik.warnung : Optik.text
                    }
                    Schrift {
                        x: 40
                        width: parent.width - 48
                        anchors.verticalCenter: parent.verticalCenter
                        text: zeile.modelData?.text ?? ""
                        color: zeile.modelData?.gefahr ? Optik.warnung : Optik.text
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: zeile.modelData !== null
                        hoverEnabled: true
                        onEntered: wurzel.stelle = zeile.index
                        onClicked: wurzel.los(zeile.modelData)
                    }
                }
            }
        }
    }
}
