import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Eingabefeld mit Beschriftung, ein- oder mehrzeilig.
Item {
    id: wurzel

    property string titel: ""
    property string hinweis: ""
    property string text: ""
    property bool mehrzeilig: false
    property bool befehl: false // feste Zeichenbreite
    property bool rechts: false
    property bool falsch: false
    signal geaendert(string neu)
    signal angenommen
    function fokus() {
        feld.forceActiveFocus();
    }

    Layout.fillWidth: true
    implicitWidth: 180
    implicitHeight: (titel !== "" ? kopf.implicitHeight + 5 : 0) + kasten.height

    Schrift {
        id: kopf
        visible: wurzel.titel !== ""
        width: parent.width
        text: wurzel.titel
        leise: true
        groesse: Optik.klein
    }
    Rectangle {
        id: kasten
        y: wurzel.titel !== "" ? kopf.implicitHeight + 5 : 0
        width: parent.width
        height: wurzel.mehrzeilig ? Math.max(wurzel.befehl ? 36 : 58, feld.implicitHeight + 18) : 36
        radius: Math.min(12, Optik.rundung * 0.7)
        color: Optik.erhoben
        border.width: feld.activeFocus ? 2 : 1
        border.color: wurzel.falsch ? Optik.warnung : feld.activeFocus ? Optik.akzent : Optik.linie
        clip: true
        MouseArea {
            anchors.fill: parent
            cursorShape: Qt.IBeamCursor
            onPressed: feld.forceActiveFocus()
        }
        // Einzeilig und mehrzeilig ist dasselbe TextEdit; Enter nimmt einzeilig an.
        Flickable {
            id: sicht
            anchors.fill: parent
            anchors.leftMargin: 11
            anchors.rightMargin: 11
            contentWidth: wurzel.mehrzeilig ? width : Math.max(width, feld.implicitWidth + 2)
            interactive: false
            clip: true
            TextEdit {
                id: feld
                y: wurzel.mehrzeilig ? 9 : Math.round((36 - implicitHeight) / 2)
                width: sicht.contentWidth
                color: Optik.text
                selectionColor: Optik.akzent
                selectedTextColor: Optik.aufAkzent
                selectByMouse: true
                activeFocusOnTab: true
                textFormat: TextEdit.PlainText
                wrapMode: wurzel.mehrzeilig ? TextEdit.Wrap : TextEdit.NoWrap
                horizontalAlignment: wurzel.rechts ? TextEdit.AlignRight : TextEdit.AlignLeft
                font.family: wurzel.befehl ? "JetBrainsMono Nerd Font" : Optik.schrift
                font.pixelSize: wurzel.befehl ? Optik.gross - 1 : Optik.gross
                Accessible.name: wurzel.titel || wurzel.hinweis
                onCursorRectangleChanged: if (!wurzel.mehrzeilig) {
                    const x = cursorRectangle.x;
                    if (x < sicht.contentX)
                        sicht.contentX = x;
                    else if (x > sicht.contentX + sicht.width - 2)
                        sicht.contentX = x - sicht.width + 2;
                }
                onActiveFocusChanged: if (activeFocus && !wurzel.mehrzeilig)
                    selectAll()
                else
                    deselect()
                onTextChanged: {
                    if (!wurzel.mehrzeilig && text.indexOf("\n") >= 0) {
                        text = text.replace(/\n+/g, " ");
                        return;
                    }
                    if (text !== wurzel.text) {
                        wurzel.text = text;
                        wurzel.geaendert(text);
                    }
                }
                Keys.onTabPressed: nextItemInFocusChain(true).forceActiveFocus()
                Keys.onBacktabPressed: nextItemInFocusChain(false).forceActiveFocus()
                Keys.onPressed: e => {
                    if (!wurzel.mehrzeilig && (e.key === Qt.Key_Return || e.key === Qt.Key_Enter)) {
                        wurzel.angenommen();
                        e.accepted = true;
                    }
                }
            }
        }
        Schrift {
            x: 11
            y: wurzel.mehrzeilig ? 9 : 0
            width: parent.width - 22
            height: wurzel.mehrzeilig ? implicitHeight : 36
            visible: feld.text === ""
            text: wurzel.hinweis
            leise: true
            horizontalAlignment: wurzel.rechts ? Text.AlignRight : Text.AlignLeft
        }
    }
    onTextChanged: if (feld.text !== text)
        feld.text = text
    Component.onCompleted: feld.text = text
}
