import QtQuick
import qs.dienste
import qs.bausteine

// Was gerade läuft, als großes Quadrat (2×2) mit allen Knöpfen. Ohne Musik steht sie nur beim Bearbeiten da.
KachelGrund {
    id: wurzel

    property bool gross: true
    readonly property var s: Medien.da ? Medien.spieler : null
    readonly property bool schmal: width < 250
    radius: Optik.kartenRundung

    component Taste: Knopf {
        height: 36
        width: 36
        radius: 18
        flach: true
        symbolGroesse: 22
    }
    component Vor: Taste {
        symbol: "skip_previous"
        enabled: wurzel.s?.canGoPrevious ?? false
        Accessible.name: Sprache.t("Zurück", "Previous")
        onGedrueckt: wurzel.s.previous()
    }
    component Spiel: Taste {
        symbol: wurzel.s?.isPlaying ? "pause" : "play_arrow"
        enabled: wurzel.s?.canTogglePlaying ?? false
        Accessible.name: Sprache.t("Wiedergabe", "Play or pause")
        onGedrueckt: wurzel.s.togglePlaying()
    }
    component Nach: Taste {
        symbol: "skip_next"
        enabled: wurzel.s?.canGoNext ?? false
        Accessible.name: Sprache.t("Weiter", "Next")
        onGedrueckt: wurzel.s.next()
    }
    component Titel: Column {
        spacing: 1
        Schrift {
            width: parent.width
            text: wurzel.s?.trackTitle ?? Sprache.t("Musik", "Music")
            font.weight: Font.DemiBold
        }
        Schrift {
            width: parent.width
            text: wurzel.s ? wurzel.s.trackArtist || wurzel.s.identity || "" : Sprache.t("Erscheint, wenn etwas läuft", "Appears when something plays")
            leise: true
            groesse: Optik.klein
        }
    }

    Item {
        anchors.fill: parent
        anchors.margins: 14
        visible: wurzel.gross
        Huelle {
            id: bild
            width: wurzel.height < 156 ? 38 : 52
            height: width
            radius: 14
        }
        Symbol {
            anchors.right: parent.right
            visible: wurzel.s !== null
            name: "graphic_eq"
            groesse: 20
            color: wurzel.s?.isPlaying ? Optik.akzent : Optik.leise
        }
        Titel {
            anchors.top: bild.bottom
            anchors.topMargin: wurzel.height < 156 ? 5 : 8
            width: parent.width
        }
        Row {
            anchors.bottom: parent.bottom
            anchors.bottomMargin: -4
            anchors.horizontalCenter: parent.horizontalCenter
            spacing: 8
            Vor {}
            Spiel {
                aktiv: enabled
            }
            Nach {}
        }
    }
    Item {
        anchors.fill: parent
        visible: !wurzel.gross
        Huelle {
            id: klein
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            width: Math.min(46, parent.height - 24)
            height: width
            radius: Math.min(width / 2, 14)
            symbolGroesse: 21
        }
        Titel {
            anchors {
                left: klein.right
                right: reihe.left
                leftMargin: 10
                rightMargin: 4
                verticalCenter: parent.verticalCenter
            }
        }
        Row {
            id: reihe
            anchors.right: parent.right
            anchors.rightMargin: 10
            anchors.verticalCenter: parent.verticalCenter
            Vor {
                visible: !wurzel.schmal
            }
            Spiel {}
            Nach {
                visible: !wurzel.schmal
            }
        }
    }
}
