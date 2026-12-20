import QtQuick
import Quickshell.Services.Mpris
import qs.dienste
import qs.bausteine

// Zurück, Wiedergabe, Weiter – mit „alles" auch Zufall und Wiederholen, falls der Player das kann.
Row {
    id: wurzel

    property real gross: 46
    property bool alles: false
    readonly property var s: Medien.spieler
    spacing: 6

    component Klein: Knopf {
        anchors.verticalCenter: parent.verticalCenter
        width: wurzel.gross * 0.8
        height: width
        radius: width / 2
        flach: true
        symbolGroesse: wurzel.gross * 0.5
    }

    Klein {
        visible: wurzel.alles && (wurzel.s?.shuffleSupported ?? false)
        readonly property bool ein: wurzel.s?.shuffle ?? false
        aktiv: ein
        symbol: "shuffle"
        symbolGroesse: wurzel.gross * 0.38
        enabled: wurzel.s?.canControl ?? false
        Accessible.name: Sprache.t("Zufall", "Shuffle")
        onGedrueckt: wurzel.s.shuffle = !ein
    }
    Klein {
        symbol: "skip_previous"
        enabled: wurzel.s?.canGoPrevious ?? false
        Accessible.name: Sprache.t("Zurück", "Previous")
        onGedrueckt: wurzel.s.previous()
    }
    Knopf {
        width: wurzel.gross
        height: width
        radius: width / 2
        aktiv: true
        symbol: Medien.laeuft ? "pause" : "play_arrow"
        symbolGroesse: width * 0.56
        enabled: wurzel.s?.canTogglePlaying ?? false
        Accessible.name: Sprache.t("Wiedergabe", "Play or pause")
        onGedrueckt: wurzel.s.togglePlaying()
    }
    Klein {
        symbol: "skip_next"
        enabled: wurzel.s?.canGoNext ?? false
        Accessible.name: Sprache.t("Weiter", "Next")
        onGedrueckt: wurzel.s.next()
    }
    Klein {
        visible: wurzel.alles && (wurzel.s?.loopSupported ?? false)
        readonly property int art: wurzel.s?.loopState ?? MprisLoopState.None
        aktiv: art !== MprisLoopState.None
        symbol: art === MprisLoopState.Track ? "repeat_one" : "repeat"
        symbolGroesse: wurzel.gross * 0.38
        enabled: wurzel.s?.canControl ?? false
        Accessible.name: Sprache.t("Wiederholen", "Repeat")
        onGedrueckt: wurzel.s.loopState = art === MprisLoopState.None ? MprisLoopState.Playlist : art === MprisLoopState.Playlist ? MprisLoopState.Track : MprisLoopState.None
    }
}
