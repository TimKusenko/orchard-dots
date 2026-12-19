import QtQuick
import qs.dienste

// Rückfrage über dem ganzen Fenster. Nichts Wichtiges passiert ohne sie.
// frage("Löschen?", "3 Dateien …", "Löschen", true, () => …)
FocusScope {
    id: wurzel

    property string titel: ""
    property string text: ""
    property string knopf: ""
    property bool gefahr: false
    property var dann: null
    property Item _vorher: null

    anchors.fill: parent
    visible: false
    z: 100

    function frage(t, beschreibung, beschriftung, istGefahr, aktion) {
        titel = t;
        text = beschreibung;
        knopf = beschriftung;
        gefahr = istGefahr === true;
        dann = aktion;
        _vorher = wurzel.Window.activeFocusItem;
        visible = true;
        // Bei Gefahr liegt der Fokus auf „Abbrechen", damit Enter nichts zerstört.
        (gefahr ? nein : ja).forceActiveFocus();
    }
    function zu(los) {
        const f = dann;
        dann = null;
        visible = false;
        _vorher?.forceActiveFocus();
        if (los && f)
            f();
    }
    Keys.onEscapePressed: zu(false)

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.45)
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            onWheel: e => e.accepted = true
        }
    }
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(460, parent.width - 40)
        height: spalte.implicitHeight + 44
        radius: Optik.rundung
        color: Optik.dunkel ? "#24262c" : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        Column {
            id: spalte
            x: 22
            y: 22
            width: parent.width - 44
            spacing: 12
            Schrift {
                width: parent.width
                text: wurzel.titel
                groesse: Optik.gross + 4
                font.weight: Font.Bold
                wrapMode: Text.Wrap
            }
            Flickable {
                width: parent.width
                height: Math.min(260, inhalt.implicitHeight)
                contentHeight: inhalt.implicitHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds
                visible: wurzel.text !== ""
                Schrift {
                    id: inhalt
                    width: parent.width
                    text: wurzel.text
                    wrapMode: Text.Wrap
                    elide: Text.ElideNone
                    leise: true
                }
            }
            Row {
                anchors.right: parent.right
                spacing: 8
                Knopf {
                    id: nein
                    text: Sprache.t("Abbrechen", "Cancel")
                    onGedrueckt: wurzel.zu(false)
                    KeyNavigation.tab: ja
                }
                Knopf {
                    id: ja
                    text: wurzel.knopf
                    aktiv: !wurzel.gefahr
                    farbe: wurzel.gefahr ? Optik.warnung : "transparent"
                    onGedrueckt: wurzel.zu(true)
                    KeyNavigation.tab: nein
                }
            }
        }
    }
}
