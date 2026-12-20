import QtQuick
import Quickshell.Widgets
import qs.dienste
import qs.bausteine

Column {
    id: wurzel

    readonly property var s: Medien.spieler
    readonly property real laenge: s?.lengthSupported ? s.length : 0
    property real ort: s?.position ?? 0
    function zeit(t) {
        const n = Math.max(0, Math.floor(t));
        return Math.floor(n / 60) + ":" + String(n % 60).padStart(2, "0");
    }
    width: 310
    spacing: 12

    // Die Stelle im Lied meldet niemand von selbst; gefragt wird nur, solange die Info offen ist.
    Timer {
        interval: 1000
        running: (wurzel.s?.isPlaying ?? false) && wurzel.laenge > 0
        repeat: true
        triggeredOnStart: true
        onTriggered: wurzel.ort = wurzel.s?.position ?? 0
    }
    Item {
        width: parent.width
        height: 84
        ClippingRectangle {
            id: huelle
            width: 84
            height: 84
            radius: Optik.kartenRundung
            color: Optik.beruehrt
            Symbol {
                anchors.centerIn: parent
                name: "album"
                groesse: 38
                color: Optik.leise
            }
            Image {
                anchors.fill: parent
                source: wurzel.s?.trackArtUrl ?? ""
                sourceSize: Qt.size(168, 168)
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
            }
        }
        Column {
            anchors {
                left: huelle.right
                leftMargin: 14
                right: parent.right
            }
            spacing: 1
            Schrift {
                width: parent.width
                text: wurzel.s?.trackTitle ?? ""
                groesse: Optik.gross + 2
                font.weight: Font.Bold
            }
            Schrift {
                width: parent.width
                text: wurzel.s?.trackArtist || wurzel.s?.identity || ""
                leise: true
                groesse: Optik.klein
            }
            Item {
                width: 1
                height: 5
            }
            Row {
                spacing: 4
                x: -4
                component Taste: Knopf {
                    width: 38
                    height: 38
                    radius: 19
                    flach: true
                    symbolGroesse: 24
                }
                Taste {
                    symbol: "skip_previous"
                    enabled: wurzel.s?.canGoPrevious ?? false
                    Accessible.name: Sprache.t("Zurück", "Previous")
                    onGedrueckt: wurzel.s.previous()
                }
                Taste {
                    aktiv: true
                    symbol: wurzel.s?.isPlaying ? "pause" : "play_arrow"
                    enabled: wurzel.s?.canTogglePlaying ?? false
                    Accessible.name: Sprache.t("Wiedergabe", "Play or pause")
                    onGedrueckt: wurzel.s.togglePlaying()
                }
                Taste {
                    symbol: "skip_next"
                    enabled: wurzel.s?.canGoNext ?? false
                    Accessible.name: Sprache.t("Weiter", "Next")
                    onGedrueckt: wurzel.s.next()
                }
            }
        }
    }
    Row {
        visible: wurzel.laenge > 0
        spacing: 9
        component Stelle: Schrift {
            anchors.verticalCenter: parent.verticalCenter
            width: 32
            leise: true
            groesse: Optik.klein - 1
            font.features: ({ tnum: 1 })
        }
        Stelle {
            text: wurzel.zeit(wurzel.ort)
        }
        Regler {
            anchors.verticalCenter: parent.verticalCenter
            width: wurzel.width - 82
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
        Stelle {
            horizontalAlignment: Text.AlignRight
            text: wurzel.zeit(wurzel.laenge)
        }
    }
}
