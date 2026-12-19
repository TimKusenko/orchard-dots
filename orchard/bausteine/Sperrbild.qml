import QtQuick
import Quickshell
import qs.dienste

// Gemeinsames Bild von Sperre und Login: Uhr oben, Name und Passwort unten.
Item {
    id: wurzel

    property string eingabe: ""
    property string meldung: ""
    property string name: ""
    property bool beschaeftigt: false
    property bool extras: true
    property url bild: Bild.quelle
    property alias unten: zusatz.data
    signal getippt(string t)
    signal fertig

    function wackle() {
        feld.text = "";
        wackeln.restart();
        feld.forceActiveFocus();
    }
    property real auf: 0
    Component.onCompleted: {
        auf = 1;
        feld.forceActiveFocus();
    }
    Behavior on auf {
        NumberAnimation {
            duration: Bewegung.oeffnen * 1.4
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Bewegung.weich
        }
    }

    Image {
        anchors.fill: parent
        source: wurzel.bild
        fillMode: Image.PreserveAspectCrop
        sourceSize: Qt.size(wurzel.width, 0)
        asynchronous: true
        scale: 1.06 - 0.06 * wurzel.auf
    }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            GradientStop {
                position: 0
                color: Qt.rgba(0, 0, 0, 0.42)
            }
            GradientStop {
                position: 0.5
                color: Qt.rgba(0, 0, 0, 0.12)
            }
            GradientStop {
                position: 1
                color: Qt.rgba(0, 0, 0, 0.55)
            }
        }
        opacity: wurzel.auf
    }
    SystemClock {
        id: uhr
        precision: SystemClock.Minutes
    }
    Column {
        anchors.horizontalCenter: parent.horizontalCenter
        y: wurzel.height * 0.11 - 30 * (1 - wurzel.auf)
        opacity: wurzel.auf
        Schrift {
            anchors.horizontalCenter: parent.horizontalCenter
            text: uhr.date.toLocaleString(Sprache.gebiet, "dddd, d. MMMM")
            groesse: Math.round(wurzel.height * 0.026)
            font.weight: Font.DemiBold
            color: "#f2ffffff"
        }
        Schrift {
            anchors.horizontalCenter: parent.horizontalCenter
            text: uhr.date.toLocaleString(Sprache.gebiet, "HH:mm")
            groesse: Math.round(wurzel.height * 0.15)
            font.weight: Font.Bold
            font.letterSpacing: -3
            color: "#f7ffffff"
        }
    }

    Column {
        id: anmeldung
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.bottom: parent.bottom
        anchors.bottomMargin: wurzel.height * 0.13 - 30 * (1 - wurzel.auf)
        opacity: wurzel.auf
        spacing: 12
        Rectangle {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 74
            height: 74
            radius: 37
            color: "#38ffffff"
            border.width: 1
            border.color: "#55ffffff"
            Schrift {
                anchors.centerIn: parent
                text: wurzel.name.charAt(0).toUpperCase()
                groesse: 32
                font.weight: Font.DemiBold
                color: "#ffffff"
            }
        }
        Schrift {
            anchors.horizontalCenter: parent.horizontalCenter
            text: wurzel.name
            groesse: 17
            font.weight: Font.DemiBold
            color: "#ffffff"
        }
        Rectangle {
            id: kapsel
            anchors.horizontalCenter: parent.horizontalCenter
            width: 260
            height: 40
            radius: 20
            color: "#3dffffff"
            border.width: 1
            border.color: wurzel.meldung !== "" ? "#ff8a80" : "#66ffffff"
            transform: Translate {
                id: ruck
            }
            SequentialAnimation {
                id: wackeln
                loops: 3
                NumberAnimation {
                    target: ruck
                    property: "x"
                    to: -9
                    duration: 45
                }
                NumberAnimation {
                    target: ruck
                    property: "x"
                    to: 9
                    duration: 70
                }
                NumberAnimation {
                    target: ruck
                    property: "x"
                    to: 0
                    duration: 45
                }
            }
            TextInput {
                id: feld
                anchors {
                    left: parent.left
                    right: pfeil.left
                    leftMargin: 18
                    rightMargin: 4
                    verticalCenter: parent.verticalCenter
                }
                clip: true
                focus: true
                echoMode: TextInput.Password
                passwordCharacter: "●"
                inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                readOnly: wurzel.beschaeftigt
                color: "#ffffff"
                font.family: Optik.schrift
                font.pixelSize: 15
                Accessible.name: Sprache.t("Passwort", "Password")
                onTextEdited: wurzel.getippt(text)
                onAccepted: wurzel.fertig()
                Keys.onEscapePressed: {
                    text = "";
                    wurzel.getippt("");
                }
                Schrift {
                    visible: feld.text === ""
                    text: Sprache.t("Passwort", "Password")
                    groesse: 15
                    color: "#b8ffffff"
                }
            }
            Rectangle {
                id: pfeil
                anchors {
                    right: parent.right
                    rightMargin: 5
                    verticalCenter: parent.verticalCenter
                }
                width: 30
                height: 30
                radius: 15
                color: feld.text !== "" ? "#ffffff" : "#33ffffff"
                Symbol {
                    anchors.centerIn: parent
                    name: wurzel.beschaeftigt ? "hourglass_empty" : "arrow_forward"
                    color: feld.text !== "" ? "#17181c" : "#ffffff"
                }
                MouseArea {
                    anchors.fill: parent
                    onClicked: wurzel.fertig()
                }
            }
        }
        Schrift {
            anchors.horizontalCenter: parent.horizontalCenter
            height: 18
            text: wurzel.meldung
            color: "#ffb4ab"
        }
    }

    Row {
        id: zusatz
        anchors {
            right: parent.right
            bottom: parent.bottom
            margins: 24
        }
        spacing: 10
    }
    Row {
        anchors {
            left: parent.left
            bottom: parent.bottom
            margins: 26
        }
        spacing: 6
        visible: wurzel.extras && Akku.da
        Symbol {
            name: Akku.symbol
            voll: true
            color: "#ffffff"
        }
        Schrift {
            text: Akku.prozent + " %"
            color: "#ffffff"
        }
    }
    Row {
        anchors {
            right: parent.right
            bottom: parent.bottom
            margins: 22
        }
        spacing: 12
        visible: wurzel.extras && Medien.da && Einstellungen.wert("sperre.musik", true)
        Schrift {
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(implicitWidth, 260)
            text: (Medien.spieler?.trackTitle ?? "") + (Medien.spieler?.trackArtist ? " – " + Medien.spieler.trackArtist : "")
            color: "#ffffff"
        }
        Symbol {
            anchors.verticalCenter: parent.verticalCenter
            name: Medien.spieler?.isPlaying ? "pause_circle" : "play_circle"
            groesse: 30
            color: "#ffffff"
            MouseArea {
                anchors.fill: parent
                onClicked: Medien.spieler.togglePlaying()
            }
        }
    }
}
