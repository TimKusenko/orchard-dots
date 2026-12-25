import QtQuick
import qs.dienste
import qs.bausteine
import "Farbe.js" as Farbe

// Menü an der Maus. zeige(x, y, [{symbol, text, tun, gefahr, aus}, null, …]); null ist eine Trennlinie.
// {farben: [{name, an}], waehle: name => …} ist eine Zeile mit Farbpunkten (Markierungen).
FocusScope {
    id: wurzel

    property var punkte: []
    property int stelle: -1
    property point ort
    property Item _vorher: null

    anchors.fill: parent
    visible: false
    z: 80

    function zeige(x, y, liste, breite) {
        kasten.width = Math.min(breite ?? 260, width - 12);
        punkte = liste.filter(p => p === null || !p.aus);
        stelle = -1;
        _vorher = wurzel.Window.activeFocusItem;
        visible = true;
        ort = Qt.point(x, y);
        wurzel.forceActiveFocus();
    }
    function zu() {
        visible = false;
        _vorher?.forceActiveFocus();
    }
    function los(p) {
        zu();
        p.tun();
    }
    function weiter(um) {
        let i = stelle;
        do
            i = (i + um + punkte.length) % punkte.length;
        while (punkte[i] === null || punkte[i].farben);
        stelle = i;
    }
    Keys.onPressed: e => {
        e.accepted = true;
        if (e.key === Qt.Key_Escape)
            zu();
        else if (e.key === Qt.Key_Down)
            weiter(1);
        else if (e.key === Qt.Key_Up)
            weiter(stelle < 0 ? 0 : -1);
        else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter) && punkte[stelle] && punkte[stelle].tun)
            los(punkte[stelle]);
    }

    MouseArea {
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onPressed: wurzel.zu()
        onWheel: wurzel.zu()
    }
    Rectangle {
        id: kasten
        x: Math.max(6, Math.min(wurzel.ort.x, wurzel.width - width - 6))
        y: Math.max(6, Math.min(wurzel.ort.y, wurzel.height - height - 6))
        height: Math.min(spalte.height + 12, wurzel.height - 12)
        radius: Math.min(14, Optik.rundung)
        color: Optik.dunkel ? "#24262c" : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        Flickable {
            id: rolle
            anchors.fill: parent
            anchors.margins: 6
            contentHeight: spalte.height
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Column {
                id: spalte
                width: rolle.width
                Repeater {
                    model: wurzel.punkte
                    Item {
                        id: zeile
                        required property var modelData
                        required property int index
                        readonly property bool strich: modelData === null
                        readonly property bool farbzeile: !strich && modelData.farben !== undefined
                        width: spalte.width
                        height: strich ? 9 : farbzeile ? 34 : 32
                        Accessible.role: strich ? Accessible.Separator : Accessible.MenuItem
                        Accessible.name: modelData?.text ?? ""
                        Rectangle {
                            visible: zeile.strich
                            anchors.centerIn: parent
                            width: parent.width - 12
                            height: 1
                            color: Optik.linie
                        }
                        Row {
                            visible: zeile.farbzeile
                            x: 9
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 6
                            Repeater {
                                model: zeile.farbzeile ? zeile.modelData.farben : []
                                Rectangle {
                                    id: punkt
                                    required property var modelData
                                    width: 22
                                    height: 22
                                    radius: 11
                                    color: Farbe.farbe(modelData.name, Optik.akzent, Optik.dunkel)
                                    border.width: punktMaus.containsMouse ? 2 : 0
                                    border.color: Optik.text
                                    Accessible.role: Accessible.CheckBox
                                    Accessible.checked: modelData.an
                                    Accessible.name: Sprache.t(Farbe.de(modelData.name), Farbe.en(modelData.name))
                                    Symbol {
                                        anchors.centerIn: parent
                                        visible: punkt.modelData.an
                                        name: "check"
                                        groesse: 15
                                        color: "#ffffff"
                                    }
                                    MouseArea {
                                        id: punktMaus
                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: {
                                            const z = zeile.modelData, f = punkt.modelData;
                                            wurzel.zu();
                                            z.waehle(f.name, !f.an);
                                        }
                                    }
                                }
                            }
                        }
                        Rectangle {
                            visible: !zeile.strich && !zeile.farbzeile && wurzel.stelle === zeile.index
                            anchors.fill: parent
                            radius: 8
                            color: Optik.beruehrt
                        }
                        Symbol {
                            id: bild
                            x: 9
                            anchors.verticalCenter: parent.verticalCenter
                            visible: !zeile.farbzeile
                            name: zeile.modelData?.symbol ?? ""
                            groesse: 17
                            color: zeile.modelData?.gefahr ? Optik.warnung : Optik.text
                        }
                        Schrift {
                            anchors {
                                left: parent.left
                                right: taste.left
                                leftMargin: 36
                                verticalCenter: parent.verticalCenter
                            }
                            text: zeile.modelData?.text ?? ""
                            color: zeile.modelData?.gefahr ? Optik.warnung : Optik.text
                        }
                        Schrift {
                            id: taste
                            anchors {
                                right: parent.right
                                rightMargin: 10
                                verticalCenter: parent.verticalCenter
                            }
                            leise: true
                            groesse: Optik.klein
                            text: zeile.modelData?.taste ?? ""
                        }
                        MouseArea {
                            anchors.fill: parent
                            hoverEnabled: true
                            enabled: !zeile.strich && !zeile.farbzeile
                            onEntered: wurzel.stelle = zeile.index
                            onClicked: wurzel.los(zeile.modelData)
                        }
                    }
                }
            }
        }
    }
}
