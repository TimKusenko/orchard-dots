import QtQuick
import qs.dienste
import qs.bausteine

// Verdecktes Eingabefeld für Geheimes: kein Vorschlagen, keine Eingabehilfe, Auge zum kurz Zeigen.
// Wird beim Ausblenden geleert, damit nichts länger als nötig im Speicher der Oberfläche liegt.
Item {
    id: wurzel

    property alias text: feld.text
    property string hinweis: ""
    property bool fehler: false
    property bool beschaeftigt: false
    property bool pfeil: false
    property bool zeigen: false
    property bool fest: false // feste Schriftbreite (zum Lesen erzeugter Passwörter)
    signal angenommen

    function forceActiveFocus() {
        feld.forceActiveFocus();
    }
    implicitHeight: 40
    onVisibleChanged: if (!visible) {
        feld.text = "";
        zeigen = false;
    }

    Rectangle {
        anchors.fill: parent
        radius: Math.min(height / 2, Optik.rundung * 0.7)
        color: Optik.erhoben
        border.width: feld.activeFocus || wurzel.fehler ? 2 : 1
        border.color: wurzel.fehler ? Optik.warnung : feld.activeFocus ? Optik.akzent : Optik.linie
        Behavior on border.color {
            ColorAnimation {
                duration: Bewegung.effekt
            }
        }
    }
    Symbol {
        id: schloss
        x: 13
        anchors.verticalCenter: parent.verticalCenter
        name: "lock"
        voll: true
        groesse: 17
        color: Optik.leise
    }
    TextInput {
        id: feld
        anchors {
            left: schloss.right
            right: knoepfe.left
            leftMargin: 9
            rightMargin: 6
            verticalCenter: parent.verticalCenter
        }
        clip: true
        echoMode: wurzel.zeigen ? TextInput.Normal : TextInput.Password
        passwordCharacter: "●"
        inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText | Qt.ImhNoAutoUppercase | Qt.ImhHiddenText
        readOnly: wurzel.beschaeftigt
        color: Optik.text
        selectionColor: Optik.akzent
        selectedTextColor: Optik.aufAkzent
        font.family: wurzel.fest || wurzel.zeigen ? Optik.schriftFest : Optik.schrift
        font.pixelSize: 15
        selectByMouse: true
        Accessible.name: wurzel.hinweis
        Accessible.passwordEdit: true
        onAccepted: wurzel.angenommen()
        Keys.onEscapePressed: event => {
            if (text === "") {
                event.accepted = false;
                return;
            }
            text = "";
        }
        Schrift {
            anchors.verticalCenter: parent.verticalCenter
            visible: feld.text === ""
            text: wurzel.hinweis
            leise: true
            groesse: 15
        }
    }
    Row {
        id: knoepfe
        anchors {
            right: parent.right
            rightMargin: 4
            verticalCenter: parent.verticalCenter
        }
        spacing: 2
        Knopf {
            width: 32
            height: 32
            flach: true
            activeFocusOnTab: false
            visible: feld.text !== ""
            symbol: wurzel.zeigen ? "visibility_off" : "visibility"
            Accessible.name: wurzel.zeigen ? Sprache.t("Verbergen", "Hide") : Sprache.t("Zeigen", "Show")
            onGedrueckt: wurzel.zeigen = !wurzel.zeigen
        }
        Rectangle {
            visible: wurzel.pfeil
            readonly property bool bereit: feld.text !== "" || wurzel.beschaeftigt
            width: 34
            height: 34
            radius: 17
            color: bereit ? Optik.akzent : Optik.beruehrt
            Behavior on color {
                ColorAnimation {
                    duration: Bewegung.effekt
                }
            }
            Symbol {
                anchors.centerIn: parent
                name: wurzel.beschaeftigt ? "hourglass_empty" : "arrow_forward"
                groesse: 19
                color: parent.bereit ? Optik.aufAkzent : Optik.leise
                RotationAnimation on rotation {
                    running: wurzel.beschaeftigt
                    from: 0
                    to: 360
                    duration: 1400
                    loops: Animation.Infinite
                    onStopped: parent.rotation = 0
                }
            }
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.PointingHandCursor
                onClicked: wurzel.angenommen()
            }
        }
    }
}
