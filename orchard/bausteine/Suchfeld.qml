import QtQuick
import qs.dienste

Item {
    id: wurzel

    property alias text: feld.text
    property string hinweis: ""
    property string symbol: "search"
    property bool geheim: false
    property int groesse: Optik.gross + 1
    property alias feld: feld
    property bool loeschbar: !geheim // ⊗ rechts, sobald etwas drinsteht
    signal angenommen

    implicitHeight: 36
    implicitWidth: 260

    Rectangle {
        anchors.fill: parent
        radius: Math.min(height / 2, Optik.rundung * 0.7)
        color: Optik.erhoben
        border.width: feld.activeFocus ? 2 : 1
        border.color: feld.activeFocus ? Optik.akzent : Optik.linie
    }
    Symbol {
        id: lupe
        x: 11
        anchors.verticalCenter: parent.verticalCenter
        name: wurzel.symbol
        groesse: wurzel.groesse + 4
        color: Optik.leise
    }
    TextInput {
        id: feld
        anchors.left: lupe.right
        anchors.right: weg.visible ? weg.left : parent.right
        anchors.leftMargin: 9
        anchors.rightMargin: weg.visible ? 2 : 12
        anchors.verticalCenter: parent.verticalCenter
        clip: true
        color: Optik.text
        selectionColor: Optik.akzent
        selectedTextColor: Optik.aufAkzent
        font.family: Optik.schrift
        font.pixelSize: wurzel.groesse
        echoMode: wurzel.geheim ? TextInput.Password : TextInput.Normal
        inputMethodHints: wurzel.geheim ? Qt.ImhSensitiveData | Qt.ImhNoPredictiveText : Qt.ImhNone
        selectByMouse: true
        Accessible.name: wurzel.hinweis
        onAccepted: wurzel.angenommen()
        Schrift {
            anchors.fill: parent
            visible: feld.text === ""
            text: wurzel.hinweis
            leise: true
            groesse: wurzel.groesse
        }
    }
    Item {
        id: weg
        visible: wurzel.loeschbar && feld.text !== ""
        anchors.right: parent.right
        anchors.rightMargin: 6
        anchors.verticalCenter: parent.verticalCenter
        width: 24
        height: 24
        Accessible.role: Accessible.Button
        Accessible.name: Sprache.t("Leeren", "Clear")
        Symbol {
            anchors.centerIn: parent
            name: "cancel"
            voll: true
            groesse: Math.max(16, wurzel.groesse + 2)
            color: wegMaus.containsMouse ? Optik.text : Optik.leise
        }
        MouseArea {
            id: wegMaus
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                feld.text = "";
                feld.forceActiveFocus();
            }
        }
    }
}
