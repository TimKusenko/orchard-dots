import QtQuick
import QtQuick.Layouts
import qs.dienste
import qs.bausteine

// Blatt über der Seite für Einzelheiten und Formulare. Esc schließt.
FocusScope {
    id: wurzel

    property alias titel: name.text
    property alias zusatz: neben.text
    property alias fuss: unten.data
    property string fehler: ""
    property int breite: 560
    default property alias inhalt: sicht.inhalt
    signal geschlossen

    function auf() {
        fehler = "";
        sicht.contentY = 0;
        visible = true;
        forceActiveFocus();
    }
    function zu() {
        visible = false;
        geschlossen();
    }
    anchors.fill: parent
    visible: false
    z: 40
    Keys.onEscapePressed: zu()

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.4)
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            onWheel: e => e.accepted = true
        }
    }
    Rectangle {
        anchors.centerIn: parent
        width: Math.min(wurzel.breite, parent.width - 32)
        height: Math.min(parent.height - 32, spalte.implicitHeight + 40)
        radius: Optik.rundung
        color: Optik.dunkel ? "#24262c" : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        ColumnLayout {
            id: spalte
            anchors.fill: parent
            anchors.margins: 20
            spacing: 14
            RowLayout {
                Layout.fillWidth: true
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 1
                    Schrift {
                        id: name
                        Layout.fillWidth: true
                        groesse: Optik.gross + 5
                        font.weight: Font.Bold
                    }
                    Schrift {
                        id: neben
                        Layout.fillWidth: true
                        visible: text !== ""
                        leise: true
                        groesse: Optik.klein
                    }
                }
                Knopf {
                    symbol: "close"
                    flach: true
                    Accessible.name: Sprache.t("Schließen", "Close")
                    onGedrueckt: wurzel.zu()
                }
            }
            Seite {
                id: sicht
                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.preferredHeight: contentHeight
            }
            Schrift {
                Layout.fillWidth: true
                visible: wurzel.fehler !== ""
                text: wurzel.fehler
                color: Optik.warnung
                wrapMode: Text.Wrap
                elide: Text.ElideNone
            }
            RowLayout {
                id: unten
                Layout.fillWidth: true
                visible: children.length > 0
                spacing: 8
            }
        }
    }
}
