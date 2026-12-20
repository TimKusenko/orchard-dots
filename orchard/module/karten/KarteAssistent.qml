import QtQuick
import qs.dienste
import qs.bausteine

// Frage an den Assistenten und Auskünfte ohne KI. Die Antwort erscheint in der Fläche am Rand.
Item {
    id: wurzel

    function los() {
        if (feld.text.trim() === "")
            return;
        Ki.frage(feld.text);
        feld.text = "";
    }

    Rectangle {
        id: scheibe
        x: 14
        y: 14
        width: 32
        height: 32
        radius: 16
        color: Optik.akzent
        Symbol {
            anchors.centerIn: parent
            name: "auto_awesome"
            voll: true
            color: Optik.aufAkzent
        }
    }
    Column {
        anchors {
            left: scheibe.right
            leftMargin: 10
            right: parent.right
            rightMargin: 12
            verticalCenter: scheibe.verticalCenter
        }
        Schrift {
            width: parent.width
            text: Sprache.t("Assistent", "Assistant")
            groesse: Optik.gross + 1
            font.weight: Font.Bold
        }
        Schrift {
            width: parent.width
            text: !Ki.an ? Sprache.t("Ausgeschaltet", "Turned off") : Ki.bereit ? Ki.womit : Sprache.t("Noch keine KI gewählt", "No AI chosen yet")
            leise: true
            groesse: Optik.klein
        }
    }
    MouseArea {
        width: parent.width
        height: 54
        enabled: Ki.an
        onClicked: Flaechen.oeffne("assistent")
    }

    Rectangle {
        id: kasten
        x: 14
        y: 58
        width: parent.width - 28
        height: 38
        radius: 19
        enabled: Ki.an
        opacity: enabled ? 1 : 0.5
        color: Optik.dunkel ? Optik.erhoben : Qt.rgba(0, 0, 0, 0.055)
        border.width: feld.activeFocus ? 2 : 0
        border.color: Optik.akzent
        TextInput {
            id: feld
            x: 14
            width: parent.width - 54
            height: parent.height
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            selectByMouse: true
            color: Optik.text
            selectionColor: Optik.akzent
            selectedTextColor: Optik.aufAkzent
            font.family: Optik.schrift
            font.pixelSize: Optik.gross
            Accessible.name: Sprache.t("Frage an den Assistenten", "Question for the assistant")
            onAccepted: wurzel.los()
            Schrift {
                anchors.fill: parent
                visible: feld.text === ""
                text: Sprache.t("Frag etwas …", "Ask something …")
                leise: true
            }
        }
        Knopf {
            anchors {
                right: parent.right
                rightMargin: 4
                verticalCenter: parent.verticalCenter
            }
            width: 30
            height: 30
            symbol: "arrow_upward"
            symbolGroesse: 16
            aktiv: true
            enabled: feld.text.trim() !== ""
            Accessible.name: Sprache.t("Fragen", "Ask")
            onGedrueckt: wurzel.los()
        }
    }
    Grid {
        id: gitter
        x: 14
        y: 106
        columns: 2
        spacing: 6
        readonly property var fragen: Ki.schnell.slice(0, 6)
        readonly property int reihen: Math.max(1, Math.ceil(fragen.length / 2))
        Repeater {
            model: gitter.fragen
            Item {
                id: frage
                required property var modelData
                width: (wurzel.width - 28 - gitter.spacing) / 2
                height: Math.min(36, (wurzel.height - gitter.y - 14 - gitter.spacing * (gitter.reihen - 1)) / gitter.reihen)
                activeFocusOnTab: true
                Accessible.role: Accessible.Button
                Accessible.name: Sprache.t(modelData.frageDe, modelData.frageEn)
                Accessible.onPressAction: Ki.auskunft(modelData.id, true)
                Keys.onReturnPressed: Ki.auskunft(modelData.id, true)
                Keys.onSpacePressed: Ki.auskunft(modelData.id, true)
                Rectangle {
                    anchors.fill: parent
                    radius: height / 2
                    color: maus.containsMouse ? Optik.beruehrt : Optik.dunkel ? Optik.erhoben : Qt.rgba(0, 0, 0, 0.055)
                    border.width: frage.activeFocus ? 2 : 0
                    border.color: Optik.akzent
                }
                Symbol {
                    x: 10
                    height: parent.height
                    name: frage.modelData.symbol
                    groesse: 15
                    color: Optik.akzent
                }
                Schrift {
                    x: 31
                    width: parent.width - 38
                    height: parent.height
                    text: Sprache.t(frage.modelData.de, frage.modelData.en)
                    groesse: Optik.klein + 1
                }
                MouseArea {
                    id: maus
                    anchors.fill: parent
                    enabled: Ki.an
                    hoverEnabled: true
                    onClicked: Ki.auskunft(frage.modelData.id, true)
                }
            }
        }
    }
}
