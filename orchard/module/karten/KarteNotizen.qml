import QtQuick
import qs.dienste
import qs.bausteine

Item {
    id: wurzel

    // Kopf wie bei den anderen Karten, darunter das Schreibfeld über die ganze Breite.
    Row {
        x: 14
        y: 11
        spacing: 7
        Symbol {
            anchors.verticalCenter: parent.verticalCenter
            name: "sticky_note_2"
            groesse: 16
            color: Optik.akzent
        }
        Schrift {
            anchors.verticalCenter: parent.verticalCenter
            text: Sprache.t("Notizen", "Notes")
            font.weight: Font.DemiBold
        }
    }
    Flickable {
        id: rolle
        anchors.fill: parent
        anchors.margins: 14
        anchors.topMargin: 38
        contentHeight: Math.max(height, feld.implicitHeight)
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        TextEdit {
            id: feld
            width: rolle.width
            height: Math.max(rolle.height, implicitHeight)
            wrapMode: TextEdit.Wrap
            textFormat: TextEdit.PlainText
            color: Optik.text
            font.family: Optik.schrift
            font.pixelSize: Optik.gross
            selectionColor: Optik.akzent
            selectedTextColor: Optik.aufAkzent
            selectByMouse: true
            Accessible.name: Sprache.t("Notizen", "Notes")
            text: Notizen.text
            onTextChanged: if (text !== Notizen.text)
                Notizen.setze(text)
            Connections {
                target: Notizen
                function onTextChanged() {
                    if (feld.text !== Notizen.text)
                        feld.text = Notizen.text;
                }
            }
            onCursorRectangleChanged: {
                if (cursorRectangle.y < rolle.contentY)
                    rolle.contentY = cursorRectangle.y;
                else if (cursorRectangle.y + cursorRectangle.height > rolle.contentY + rolle.height)
                    rolle.contentY = cursorRectangle.y + cursorRectangle.height - rolle.height;
            }
            Schrift {
                visible: feld.text === ""
                text: Sprache.t("Hier tippen, um etwas festzuhalten …", "Type here to jot something down …")
                leise: true
            }
        }
    }
}
