import QtQuick
import qs.dienste
import qs.bausteine

Item {
    id: wurzel

    readonly property var s: Medien.spieler
    readonly property real laenge: s?.lengthSupported ? s.length : 0
    property real ort: 0
    onLaengeChanged: ort = s?.position ?? 0
    function zeit(t) {
        const n = Math.max(0, Math.floor(t));
        return Math.floor(n / 60) + ":" + String(n % 60).padStart(2, "0");
    }

    // MPRIS meldet die Stelle nicht von selbst; nachfragen nur, solange man sie sieht.
    Timer {
        interval: 1000
        running: (wurzel.s?.isPlaying ?? false) && wurzel.laenge > 0 && !Flaechen.gesperrt
        repeat: true
        triggeredOnStart: true
        onTriggered: wurzel.ort = wurzel.s?.position ?? 0
    }

    Column {
        visible: !Medien.da
        anchors.centerIn: parent
        spacing: 8
        Symbol {
            anchors.horizontalCenter: parent.horizontalCenter
            name: "music_note"
            groesse: 40
            color: Optik.leise
        }
        Schrift {
            text: Sprache.t("Es läuft keine Musik", "Nothing is playing")
            leise: true
        }
    }
    Item {
        visible: Medien.da
        anchors.fill: parent
        anchors.margins: 14
        Rectangle {
            id: huelle
            width: 92
            height: 92
            radius: 12
            color: Optik.beruehrt
            clip: true
            Symbol {
                anchors.centerIn: parent
                name: "album"
                groesse: 40
                color: Optik.leise
            }
            Image {
                anchors.fill: parent
                source: wurzel.s?.trackArtUrl ?? ""
                sourceSize: Qt.size(184, 184)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }
        Column {
            anchors {
                left: huelle.right
                right: parent.right
                leftMargin: 12
                verticalCenter: huelle.verticalCenter
            }
            spacing: 3
            Schrift {
                width: parent.width
                text: wurzel.s?.trackTitle ?? ""
                font.weight: Font.DemiBold
                wrapMode: Text.Wrap
                maximumLineCount: 3
            }
            Schrift {
                width: parent.width
                text: wurzel.s?.trackArtist || wurzel.s?.identity || ""
                leise: true
                groesse: Optik.klein
            }
        }
        Item {
            id: stelle
            visible: wurzel.laenge > 0
            anchors.top: huelle.bottom
            anchors.topMargin: 14
            width: parent.width
            height: 26
            Regler {
                width: parent.width
                height: 8
                rad: false
                name: Sprache.t("Stelle im Lied", "Position in the track")
                enabled: wurzel.s?.canSeek ?? false
                opacity: 1
                wert: wurzel.laenge > 0 ? wurzel.ort / wurzel.laenge : 0
                onBewegt: v => {
                    wurzel.ort = v * wurzel.laenge;
                    wurzel.s.position = wurzel.ort;
                }
            }
            Schrift {
                y: 11
                text: wurzel.zeit(wurzel.ort)
                leise: true
                groesse: Optik.klein - 1
            }
            Schrift {
                y: 11
                anchors.right: parent.right
                text: wurzel.zeit(wurzel.laenge)
                leise: true
                groesse: Optik.klein - 1
            }
        }
        Row {
            anchors.bottom: parent.bottom
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8
            Knopf {
                height: 40
                flach: true
                symbol: "skip_previous"
                symbolGroesse: 24
                enabled: wurzel.s?.canGoPrevious ?? false
                Accessible.name: Sprache.t("Zurück", "Previous")
                onGedrueckt: wurzel.s.previous()
            }
            Knopf {
                width: 46
                height: 40
                aktiv: true
                symbol: wurzel.s?.isPlaying ? "pause" : "play_arrow"
                symbolGroesse: 26
                enabled: wurzel.s?.canTogglePlaying ?? false
                Accessible.name: Sprache.t("Wiedergabe", "Play or pause")
                onGedrueckt: wurzel.s.togglePlaying()
            }
            Knopf {
                height: 40
                flach: true
                symbol: "skip_next"
                symbolGroesse: 24
                enabled: wurzel.s?.canGoNext ?? false
                Accessible.name: Sprache.t("Weiter", "Next")
                onGedrueckt: wurzel.s.next()
            }
        }
    }
}
