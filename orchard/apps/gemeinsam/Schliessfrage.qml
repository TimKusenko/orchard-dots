import QtQuick
import qs.dienste
import qs.bausteine

// Frage vor dem Schließen mit ungesicherten Änderungen: Sichern / Nicht sichern / Abbrechen.
// Gehört zu AppFenster (dort ungesichert, sichernGewuenscht, sichernAbgebrochen); Enter sichert, Esc bricht ab.
FocusScope {
    id: wurzel

    property string name: ""
    property Item _vorher: null
    signal sichern
    signal verwerfen

    anchors.fill: parent
    visible: false
    z: 200

    function zeige() {
        _vorher = wurzel.Window.activeFocusItem;
        visible = true;
        ja.forceActiveFocus();
    }
    function zu() {
        visible = false;
        _vorher?.forceActiveFocus();
    }
    Keys.onEscapePressed: zu()
    Keys.onReturnPressed: {
        zu();
        sichern();
    }
    Keys.onEnterPressed: {
        zu();
        sichern();
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.45)
        opacity: wurzel.visible ? 1 : 0
        Behavior on opacity {
            NumberAnimation {
                duration: Bewegung.effekt
            }
        }
        MouseArea {
            anchors.fill: parent
            hoverEnabled: true
            acceptedButtons: Qt.AllButtons
            onWheel: e => e.accepted = true
        }
    }
    Rectangle {
        id: karte
        anchors.centerIn: parent
        width: Math.min(440, parent.width - 40)
        height: spalte.implicitHeight + 48
        radius: Optik.rundung
        color: Optik.dunkel ? "#24262c" : "#ffffff"
        border.width: 1
        border.color: Optik.linie
        scale: wurzel.visible ? 1 : 0.94
        Behavior on scale {
            NumberAnimation {
                duration: Bewegung.effekt
                easing.type: Easing.OutBack
            }
        }
        Column {
            id: spalte
            x: 24
            y: 24
            width: parent.width - 48
            spacing: 14
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: 48
                height: 48
                radius: 24
                color: Qt.alpha(Optik.akzent, 0.16)
                Symbol {
                    anchors.centerIn: parent
                    name: "save"
                    groesse: 24
                    color: Optik.akzent
                }
            }
            Schrift {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: wurzel.name !== "" ? Sprache.t("Änderungen an „%1“ sichern?", "Save changes to “%1”?").arg(wurzel.name) : Sprache.t("Änderungen sichern?", "Save changes?")
                groesse: Optik.gross + 3
                font.weight: Font.Bold
                wrapMode: Text.Wrap
            }
            Schrift {
                width: parent.width
                horizontalAlignment: Text.AlignHCenter
                text: Sprache.t("Ohne Sichern gehen die Änderungen verloren.", "Without saving, your changes will be lost.")
                wrapMode: Text.Wrap
                leise: true
            }
            Item {
                width: parent.width
                height: ja.implicitHeight
                Knopf {
                    id: weg
                    anchors.left: parent.left
                    flach: true
                    text: Sprache.t("Nicht sichern", "Don’t Save")
                    farbe: "transparent"
                    onGedrueckt: {
                        wurzel.zu();
                        wurzel.verwerfen();
                    }
                    KeyNavigation.tab: nein
                }
                Row {
                    anchors.right: parent.right
                    spacing: 8
                    Knopf {
                        id: nein
                        text: Sprache.t("Abbrechen", "Cancel")
                        onGedrueckt: wurzel.zu()
                        KeyNavigation.tab: ja
                    }
                    Knopf {
                        id: ja
                        aktiv: true
                        text: Sprache.t("Sichern", "Save")
                        onGedrueckt: {
                            wurzel.zu();
                            wurzel.sichern();
                        }
                        KeyNavigation.tab: weg
                    }
                }
            }
        }
    }
}
