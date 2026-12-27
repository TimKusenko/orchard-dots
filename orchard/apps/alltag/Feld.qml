import QtQuick
import qs.dienste
import qs.bausteine

// Eingabefeld: runde Fläche, leiser Hinweis, Rahmen in Akzentfarbe beim Tippen. falsch: roter Rahmen.
// angenommen: Enter (mehrzeilig: Strg+Enter).
Item {
    id: wurzel

    property alias text: eingabe.text
    property alias eingabe: eingabe
    property string hinweis: ""
    property string titel: "" // leise Beschriftung darüber
    property bool falsch: false
    property bool mehrzeilig: false
    property int groesse: Optik.gross
    signal angenommen

    function fokus() {
        eingabe.forceActiveFocus();
    }
    implicitWidth: 200
    implicitHeight: kasten.height + (titel !== "" ? kopf.height + 5 : 0)

    Schrift {
        id: kopf
        visible: wurzel.titel !== ""
        width: parent.width
        height: visible ? 18 : 0
        text: wurzel.titel
        leise: true
        groesse: Optik.klein
    }
    Rectangle {
        id: kasten
        y: wurzel.titel !== "" ? kopf.height + 5 : 0
        width: parent.width
        height: wurzel.mehrzeilig ? Math.max(64, eingabe.contentHeight + 18) : 34
        radius: wurzel.mehrzeilig ? 10 : Math.min(height / 2, 12)
        color: Optik.erhoben
        border.width: eingabe.activeFocus || wurzel.falsch ? 2 : 1
        border.color: wurzel.falsch ? Optik.warnung : eingabe.activeFocus ? Optik.akzent : Optik.linie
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
            selectByMouse: true
            activeFocusOnTab: true
            textFormat: TextEdit.PlainText
            Accessible.name: wurzel.titel || wurzel.hinweis
            Keys.onReturnPressed: e => {
                if (wurzel.mehrzeilig && !(e.modifiers & Qt.ControlModifier))
                    e.accepted = false;
                else
                    wurzel.angenommen();
            }
            Keys.onEnterPressed: wurzel.angenommen()
            Keys.onTabPressed: e => e.accepted = false
            onTextChanged: if (!wurzel.mehrzeilig && text.indexOf("\n") >= 0)
                text = text.replace(/\n+/g, " ")
        }
    }
}
