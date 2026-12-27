import QtQuick
import qs.dienste
import qs.bausteine

// Einfaches Textfeld im Stil der Suchfelder, wahlweise mehrzeilig (Notiz).
Item {
    id: wurzel

    property alias text: feld.text
    property string hinweis: ""
    property bool fest: false
    property bool fehler: false
    property bool mehrzeilig: false
    property alias feld: feld
    signal angenommen

    function forceActiveFocus() {
        feld.forceActiveFocus();
    }
    implicitHeight: mehrzeilig ? Math.max(84, feld.contentHeight + 22) : 40

    Rectangle {
        anchors.fill: parent
        radius: wurzel.mehrzeilig ? Math.min(12, Optik.rundung * 0.7) : Math.min(height / 2, Optik.rundung * 0.7)
        color: Optik.erhoben
        border.width: feld.activeFocus || wurzel.fehler ? 2 : 1
        border.color: wurzel.fehler ? Optik.warnung : feld.activeFocus ? Optik.akzent : Optik.linie
    }
    TextEdit {
        id: feld
        anchors {
            fill: parent
            leftMargin: 14
            rightMargin: 14
            topMargin: wurzel.mehrzeilig ? 11 : 0
            bottomMargin: wurzel.mehrzeilig ? 11 : 0
        }
        verticalAlignment: wurzel.mehrzeilig ? TextEdit.AlignTop : TextEdit.AlignVCenter
        wrapMode: wurzel.mehrzeilig ? TextEdit.Wrap : TextEdit.NoWrap
        clip: true
        color: Optik.text
        selectionColor: Optik.akzent
        selectedTextColor: Optik.aufAkzent
        font.family: wurzel.fest ? Optik.schriftFest : Optik.schrift
        font.pixelSize: 14
        selectByMouse: true
        activeFocusOnTab: true
        Accessible.name: wurzel.hinweis
        Keys.onReturnPressed: event => {
            if (wurzel.mehrzeilig) {
                event.accepted = false;
                return;
            }
            wurzel.angenommen();
        }
        Keys.onTabPressed: event => {
            const n = nextItemInFocusChain(true);
            if (n)
                n.forceActiveFocus();
        }
        Schrift {
            anchors.top: wurzel.mehrzeilig ? parent.top : undefined
            anchors.verticalCenter: wurzel.mehrzeilig ? undefined : parent.verticalCenter
            visible: feld.text === "" && !feld.activeFocus
            text: wurzel.hinweis
            leise: true
            groesse: 14
        }
    }
}
