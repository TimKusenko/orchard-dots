import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

// Großer Hinweis, solange ein Wecker oder Timer klingelt: Uhrzeit, Name, Schlummern und Stopp.
// Steht im Klingelfenster über allem und in der Sperre (dort ohne Entsperren bedienbar).
Item {
    id: wurzel

    readonly property var erster: Wecker.klingelt.length > 0 ? Wecker.klingelt[0] : null
    readonly property bool weckt: erster?.art === "wecker"
    // Schlummern nur, wenn der Wecker es erlaubt
    readonly property bool darfSchlummern: weckt && (Wecker.wecker.find(w => w.id === erster.id)?.schlummern ?? true) !== false
    property real auf: 0
    Component.onCompleted: auf = 1
    Behavior on auf {
        NumberAnimation {
            duration: Bewegung.oeffnen
            easing.type: Easing.OutCubic
        }
    }
    focus: true
    Keys.onEscapePressed: erster && Wecker.ausschalten(erster.id)
    Keys.onSpacePressed: erster && (darfSchlummern ? Wecker.schlummern(erster.id) : Wecker.ausschalten(erster.id))

    SystemClock {
        id: uhr
        precision: SystemClock.Seconds
    }
    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(0, 0, 0, 0.55 * wurzel.auf)
    }
    Column {
        anchors.centerIn: parent
        spacing: 14
        opacity: wurzel.auf
        scale: 0.94 + 0.06 * wurzel.auf
        // Pulsierender Ring mit Symbol
        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            width: 120
            height: 120
            Rectangle {
                id: ring
                anchors.centerIn: parent
                width: 96
                height: 96
                radius: width / 2
                color: Qt.alpha(Optik.akzent, 0.25)
                SequentialAnimation on scale {
                    running: Bewegung.an
                    loops: Animation.Infinite
                    NumberAnimation {
                        from: 1
                        to: 1.22
                        duration: 900
                        easing.type: Easing.OutCubic
                    }
                    NumberAnimation {
                        from: 1.22
                        to: 1
                        duration: 700
                        easing.type: Easing.InOutCubic
                    }
                }
            }
            Rectangle {
                anchors.centerIn: parent
                width: 80
                height: 80
                radius: 40
                color: Optik.akzent
                Symbol {
                    anchors.centerIn: parent
                    name: wurzel.weckt ? "alarm" : "timer"
                    voll: true
                    groesse: 40
                    color: Optik.aufAkzent
                }
            }
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: Qt.formatTime(uhr.date, "hh:mm")
            color: "#ffffff"
            font.family: Optik.schriftKopf
            font.pixelSize: 96
            font.weight: Font.DemiBold
            font.features: ({ tnum: 1 })
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: wurzel.erster ? (wurzel.erster.name !== "" ? wurzel.erster.name : wurzel.weckt ? Sprache.t("Wecker", "Alarm") : Sprache.t("Timer abgelaufen", "Timer finished")) : ""
            color: Qt.rgba(1, 1, 1, 0.85)
            font.family: Optik.schrift
            font.pixelSize: 22
        }
        Text {
            visible: Wecker.klingelt.length > 1
            anchors.horizontalCenter: parent.horizontalCenter
            text: Sprache.t("und " + (Wecker.klingelt.length - 1) + " weitere", "and " + (Wecker.klingelt.length - 1) + " more")
            color: Qt.rgba(1, 1, 1, 0.6)
            font.family: Optik.schrift
            font.pixelSize: 14
        }
        Item {
            width: 1
            height: 18
        }
        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 14
            Gross {
                visible: wurzel.darfSchlummern
                text: Sprache.t("Schlummern", "Snooze")
                hell: false
                onGedrueckt: Wecker.schlummern(wurzel.erster.id)
            }
            Gross {
                text: wurzel.weckt ? Sprache.t("Stopp", "Stop") : Sprache.t("OK", "OK")
                hell: true
                onGedrueckt: wurzel.erster && Wecker.ausschalten(wurzel.erster.id)
            }
        }
        Text {
            visible: wurzel.weckt
            anchors.horizontalCenter: parent.horizontalCenter
            text: Sprache.t("Schlummern: " + Einstellungen.wert("uhr.schlummerMinuten", 9) + " Minuten", "Snooze: " + Einstellungen.wert("uhr.schlummerMinuten", 9) + " minutes")
            color: Qt.rgba(1, 1, 1, 0.55)
            font.family: Optik.schrift
            font.pixelSize: 13
        }
    }

    component Gross: Rectangle {
        id: k
        property string text
        property bool hell
        signal gedrueckt
        width: 168
        height: 52
        radius: 26
        color: hell ? (m.containsMouse ? "#ffffff" : Qt.rgba(1, 1, 1, 0.92)) : (m.containsMouse ? Qt.rgba(1, 1, 1, 0.3) : Qt.rgba(1, 1, 1, 0.18))
        scale: m.pressed ? 0.96 : 1
        Behavior on scale {
            NumberAnimation {
                duration: 120
            }
        }
        Text {
            anchors.centerIn: parent
            text: k.text
            color: k.hell ? "#16171a" : "#ffffff"
            font.family: Optik.schrift
            font.pixelSize: 17
            font.weight: Font.DemiBold
        }
        MouseArea {
            id: m
            anchors.fill: parent
            hoverEnabled: true
            onClicked: k.gedrueckt()
        }
    }
}
