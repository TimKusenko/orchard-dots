import QtQuick
import qs.dienste
import qs.bausteine

// Eingabefeld: runde Fläche, leiser Hinweis, Rahmen in Akzentfarbe beim Tippen. falsch: roter Rahmen.
Item {
    id: wurzel

    property alias text: eingabe.text
    property alias eingabe: eingabe
    property string hinweis: ""
    property bool falsch: false
    property bool mehrzeilig: false
    property int groesse: Optik.gross
    property bool fett: false
    signal fertig
    signal getippt

    implicitWidth: 200
    implicitHeight: mehrzeilig ? Math.max(64, eingabe.contentHeight + 18) : 34

    Rectangle {
        anchors.fill: parent
        radius: wurzel.mehrzeilig ? 10 : Math.min(height / 2, 12)
        color: Optik.erhoben
        border.width: eingabe.activeFocus || wurzel.falsch ? 2 : 1
        border.color: wurzel.falsch ? Optik.warnung : eingabe.activeFocus ? Optik.akzent : Optik.linie
    }
    Schrift {
        anchors.fill: eingabe
        verticalAlignment: wurzel.mehrzeilig ? Text.AlignTop : Text.AlignVCenter
        visible: eingabe.text === "" && !eingabe.preeditText
        text: wurzel.hinweis
        leise: true
        groesse: wurzel.groesse
    }
    TextEdit {
        id: eingabe
        x: 12
        y: wurzel.mehrzeilig ? 9 : 0
        width: parent.width - 24
        height: wurzel.mehrzeilig ? parent.height - 18 : parent.height
        verticalAlignment: wurzel.mehrzeilig ? TextEdit.AlignTop : TextEdit.AlignVCenter
        wrapMode: wurzel.mehrzeilig ? TextEdit.Wrap : TextEdit.NoWrap
        clip: true
        color: Optik.text
        selectionColor: Qt.alpha(Optik.akzent, 0.4)
        selectedTextColor: Optik.text
        font.family: Optik.schrift
        font.pixelSize: wurzel.groesse
        font.weight: wurzel.fett ? Font.DemiBold : Font.Normal
        selectByMouse: true
        activeFocusOnTab: true
        textFormat: TextEdit.PlainText
        onTextChanged: wurzel.getippt()
        Keys.onReturnPressed: e => {
            if (wurzel.mehrzeilig && !(e.modifiers & Qt.ControlModifier))
                e.accepted = false;
            else
                wurzel.fertig();
        }
        Keys.onEnterPressed: wurzel.fertig()
        Keys.onTabPressed: e => {
            e.accepted = false;
        }
        onActiveFocusChanged: if (!activeFocus)
            wurzel.fertig()
    }
}
