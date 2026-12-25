import QtQuick
import qs.dienste
import qs.bausteine

// Menü an der Maus: zeige(von, x, y, [{symbol?, text, tun, haken?, gefahr?, aus?} | null | {kopf: "…"}]).
// null ist ein Strich, {kopf} eine leise Zwischenüberschrift. Pfeiltasten, Enter, Esc.
FocusScope {
    id: wurzel

    property var punkte: []
    property int stelle: -1
    property Item _vorher: null
    property bool unten: false // aufklappen nach oben (über der Steuerleiste des Spielers)
    readonly property bool offen: visible

    anchors.fill: parent
    visible: false
    z: 90

    function zeige(von, x, y, liste, nachOben) {
        const p = von.mapToItem(wurzel, x, y);
        punkte = liste.filter(q => q === null || !q.aus);
        stelle = -1;
        unten = !!nachOben;
        _vorher = wurzel.Window.activeFocusItem;
        // Höhe aus den Punkten: die Spalte ordnet sich erst später an.
        const h = Math.min(punkte.reduce((s, q) => s + (q === null ? 9 : q.kopf !== undefined ? 28 : 34), 12), height - 16);
        kasten.x = Math.max(8, Math.min(nachOben ? p.x - kasten.width / 2 : p.x, width - kasten.width - 8));
        kasten.y = Math.max(8, Math.min(nachOben ? p.y - h : p.y, height - h - 8));
        visible = true;
        forceActiveFocus();
    }
    function zu() {
        visible = false;
        _vorher?.forceActiveFocus();
    }
    function los(q) {
        zu();
        q.tun();
    }
    function waehlbar(q) {
        return q !== null && q.kopf === undefined;
    }
    Keys.onPressed: e => {
        e.accepted = true;
        let i = stelle;
        if (e.key === Qt.Key_Escape)
            zu();
        else if ((e.key === Qt.Key_Down || e.key === Qt.Key_Up) && punkte.some(waehlbar)) {
            do
                i = (i + (e.key === Qt.Key_Down ? 1 : -1) + punkte.length) % punkte.length;
            while (!waehlbar(punkte[i]));
            stelle = i;
        } else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && waehlbar(punkte[stelle] ?? null))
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
        width: 260
        height: Math.min(spalte.height + 12, wurzel.height - 16)
        radius: Math.min(16, Optik.rundung)
        color: Rahmen.karte
        border.width: 1
        border.color: Optik.linie
        clip: true
        opacity: wurzel.visible ? 1 : 0
        scale: wurzel.visible ? 1 : 0.96
        transformOrigin: wurzel.unten ? Item.Bottom : Item.Top
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        Behavior on scale {
            NumberAnimation {
                duration: Bewegung.effekt
                easing.type: Easing.BezierSpline
                easing.bezierCurve: Bewegung.weich
            }
        }
        Flickable {
            anchors.fill: parent
            anchors.margins: 6
            contentHeight: spalte.height
            boundsBehavior: Flickable.StopAtBounds
            clip: true
            Column {
                id: spalte
                width: parent.width
                Repeater {
                    model: wurzel.punkte
                    Item {
                        id: zeile
                        required property var modelData
                        required property int index
                        readonly property bool kopf: modelData !== null && modelData.kopf !== undefined
                        width: spalte.width
                        height: modelData === null ? 9 : kopf ? 28 : 34
                        Rectangle {
                            visible: zeile.modelData === null
                            anchors.centerIn: parent
                            width: parent.width - 16
                            height: 1
                            color: Optik.linie
                        }
                        Schrift {
                            visible: zeile.kopf
                            x: 12
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: 5
                            text: zeile.modelData?.kopf ?? ""
                            groesse: Optik.klein
                            leise: true
                            font.weight: Font.DemiBold
                        }
                        Rectangle {
                            visible: wurzel.waehlbar(zeile.modelData) && wurzel.stelle === zeile.index
                            anchors.fill: parent
                            radius: 10
                            color: Optik.beruehrt
                        }
                        Symbol {
                            visible: wurzel.waehlbar(zeile.modelData)
                            x: 10
                            anchors.verticalCenter: parent.verticalCenter
                            name: zeile.modelData?.haken ? "check" : zeile.modelData?.symbol ?? ""
                            color: zeile.modelData?.gefahr ? Optik.warnung : zeile.modelData?.haken ? Optik.akzent : Optik.text
                        }
                        Schrift {
                            visible: wurzel.waehlbar(zeile.modelData)
                            x: 40
                            width: parent.width - 48
                            anchors.verticalCenter: parent.verticalCenter
                            text: zeile.modelData?.text ?? ""
                            color: zeile.modelData?.gefahr ? Optik.warnung : Optik.text
                            font.weight: zeile.modelData?.haken ? Font.DemiBold : Font.Normal
                        }
                        MouseArea {
                            anchors.fill: parent
                            enabled: wurzel.waehlbar(zeile.modelData)
                            hoverEnabled: true
                            onEntered: wurzel.stelle = zeile.index
                            onClicked: wurzel.los(zeile.modelData)
                        }
                    }
                }
            }
        }
    }
}
