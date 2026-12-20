import QtQuick
import Quickshell
import qs.dienste
import qs.bausteine

Item {
    id: wurzel

    readonly property var s: Medien.spieler
    readonly property bool strahlen: Einstellungen.wert("uebersicht.strahlen", true)
    implicitHeight: 310
    Component.onCompleted: Medien.gebraucht++
    Component.onDestruction: Medien.gebraucht--

    Item {
        id: buehne
        x: 4
        width: 310
        height: parent.height
        Loader {
            anchors.centerIn: parent
            active: wurzel.strahlen
            sourceComponent: Strahlen {
                innen: 102
                lang: 46
                laeuft: Medien.laeuft
            }
        }
        Huelle {
            anchors.centerIn: parent
            width: wurzel.strahlen ? 188 : 250
            height: width
            ring: !wurzel.strahlen
        }
    }

    // Nichts läuft
    Column {
        visible: !Medien.da
        anchors {
            left: buehne.right
            right: parent.right
            leftMargin: 26
            rightMargin: 20
            verticalCenter: parent.verticalCenter
        }
        spacing: 8
        Schrift {
            text: Sprache.t("Gerade ist es still", "It’s quiet right now")
            groesse: 24
            font.weight: Font.DemiBold
        }
        Schrift {
            width: parent.width
            wrapMode: Text.Wrap
            leise: true
            lineHeight: 1.25
            text: Sprache.t("Starte Musik oder ein Video – im Player oder im Browser. Cover, Titel und Knöpfe erscheinen dann hier.", "Play music or a video in a player or the browser. Cover, title and controls then show up here.")
        }
    }

    Column {
        visible: Medien.da
        anchors {
            left: buehne.right
            right: parent.right
            leftMargin: 26
            rightMargin: 20
            verticalCenter: parent.verticalCenter
        }
        spacing: 0
        Schrift {
            width: parent.width
            text: wurzel.s?.trackTitle ?? ""
            groesse: 24
            font.weight: Font.DemiBold
            wrapMode: Text.Wrap
            maximumLineCount: 2
        }
        Schrift {
            width: parent.width
            topPadding: 5
            text: wurzel.s?.trackArtist || wurzel.s?.identity || ""
            groesse: Optik.gross + 2
            color: Optik.akzent
        }
        Schrift {
            width: parent.width
            topPadding: 2
            visible: text !== ""
            text: wurzel.s?.trackAlbum ?? ""
            leise: true
        }
        Item {
            width: 1
            height: 20
        }
        Regler {
            visible: Medien.laenge > 0
            width: parent.width
            height: 10
            rad: false
            name: Sprache.t("Stelle im Lied", "Position in the track")
            enabled: wurzel.s?.canSeek ?? false
            opacity: 1
            wert: Medien.anteil
            onBewegt: v => Medien.springe(v)
        }
        Item {
            visible: Medien.laenge > 0
            width: parent.width
            height: 22
            Schrift {
                anchors.bottom: parent.bottom
                text: Medien.zeit(Medien.ort)
                leise: true
                groesse: Optik.klein
                font.features: ({ tnum: 1 })
            }
            Schrift {
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                text: Medien.zeit(Medien.laenge)
                leise: true
                groesse: Optik.klein
                font.features: ({ tnum: 1 })
            }
        }
        Item {
            width: 1
            height: 12
        }
        MedienKnoepfe {
            anchors.horizontalCenter: parent.horizontalCenter
            gross: 54
            spacing: 10
            alles: true
        }
        Item {
            width: 1
            height: 16
        }
        // Welcher Player? Nur nötig, wenn mehrere offen sind; sonst steht hier die Quelle.
        Flow {
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(parent.width, spieler.breite)
            spacing: 6
            Repeater {
                id: spieler
                property real breite: 0
                function miss() {
                    let b = -6;
                    for (let i = 0; i < count; i++)
                        b += (itemAt(i)?.implicitWidth ?? 0) + 6;
                    breite = Math.max(0, b);
                }
                onCountChanged: Qt.callLater(miss)
                model: Medien.alle
                Knopf {
                    id: wahl
                    required property var modelData
                    readonly property bool gewaehlt: modelData === wurzel.s
                    onImplicitWidthChanged: Qt.callLater(spieler.miss)
                    height: 30
                    radius: 15
                    symbol: modelData.isPlaying ? "graphic_eq" : "music_note"
                    symbolGroesse: 16
                    text: modelData.identity || modelData.dbusName
                    flach: !gewaehlt
                    aktiv: gewaehlt && Medien.alle.length > 1
                    onGedrueckt: Medien.waehle(modelData)
                }
            }
        }
    }
}
