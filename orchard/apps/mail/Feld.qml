import QtQuick
import qs.dienste
import qs.bausteine

// Beschriftetes Eingabefeld für die Einrichtung: Name darüber, Feld, wahlweise geheim (Passwort).
Column {
    id: wurzel

    property string titel: ""
    property alias text: eingabe.text
    property string hinweis: ""
    property bool geheim: false
    property alias feld: eingabe
    signal angenommen

    spacing: 6
    Schrift {
        visible: wurzel.titel !== ""
        text: wurzel.titel
        groesse: Optik.klein + 1
        font.weight: Font.DemiBold
        leise: true
    }
    Rectangle {
        width: parent.width
        height: 38
        radius: Math.min(12, Optik.rundung * 0.5)
        color: Optik.erhoben
        border.width: eingabe.activeFocus ? 2 : 1
        border.color: eingabe.activeFocus ? Optik.akzent : Optik.linie
        TextInput {
            id: eingabe
            anchors.fill: parent
            anchors.leftMargin: 12
            anchors.rightMargin: zeigen.visible ? 38 : 12
            verticalAlignment: TextInput.AlignVCenter
            clip: true
            color: Optik.text
            selectionColor: Optik.akzent
            selectedTextColor: Optik.aufAkzent
            font.family: Optik.schrift
            font.pixelSize: Optik.gross + 1
            selectByMouse: true
            echoMode: wurzel.geheim && !zeigen.an ? TextInput.Password : TextInput.Normal
            inputMethodHints: wurzel.geheim ? Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase : Qt.ImhNoAutoUppercase
            Accessible.name: wurzel.titel
            onAccepted: wurzel.angenommen()
            KeyNavigation.tab: wurzel.KeyNavigation.tab
            Schrift {
                anchors.fill: parent
                visible: eingabe.text === ""
                text: wurzel.hinweis
                leise: true
                groesse: Optik.gross + 1
            }
        }
        Symbol {
            id: zeigen
            property bool an: false
            visible: wurzel.geheim
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            name: an ? "visibility_off" : "visibility"
            color: Optik.leise
            MouseArea {
                anchors.fill: parent
                anchors.margins: -6
                onClicked: zeigen.an = !zeigen.an
            }
        }
    }
}
