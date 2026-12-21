import QtQuick
import qs.dienste
import qs.bausteine

// Zufall, Zurück, Wiedergabe, Weiter, Wiederholen.
Row {
    id: wurzel

    property real gross: 52
    property bool alles: true
    readonly property var s: Bibliothek.stand
    spacing: 8

    component Klein: Knopf {
        anchors.verticalCenter: parent.verticalCenter
        width: wurzel.gross * 0.76
        height: width
        radius: width / 2
        flach: true
        symbolGroesse: wurzel.gross * 0.46
    }
    Klein {
        visible: wurzel.alles
        symbol: "shuffle"
        symbolGroesse: wurzel.gross * 0.36
        aktiv: wurzel.s.zufall ?? false
        Accessible.name: Sprache.t("Zufall", "Shuffle")
        onGedrueckt: Bibliothek.tue("modus", { zufall: !(wurzel.s.zufall ?? false) })
    }
    Klein {
        symbol: "skip_previous"
        Accessible.name: Sprache.t("Zurück", "Previous")
        onGedrueckt: Bibliothek.taste("zurueck")
    }
    Knopf {
        width: wurzel.gross
        height: width
        radius: width / 2
        aktiv: true
        symbol: Bibliothek.laeuft ? "pause" : "play_arrow"
        symbolGroesse: width * 0.54
        Accessible.name: Bibliothek.laeuft ? Sprache.t("Pause", "Pause") : Sprache.t("Abspielen", "Play")
        onGedrueckt: Bibliothek.taste("umschalten")
    }
    Klein {
        symbol: "skip_next"
        Accessible.name: Sprache.t("Weiter", "Next")
        onGedrueckt: Bibliothek.taste("weiter")
    }
    Klein {
        visible: wurzel.alles
        readonly property string w: wurzel.s.wiederholen ?? "aus"
        symbol: w === "eins" ? "repeat_one" : "repeat"
        symbolGroesse: wurzel.gross * 0.36
        aktiv: w !== "aus"
        Accessible.name: Sprache.t("Wiederholen", "Repeat")
        onGedrueckt: Bibliothek.tue("modus", { wiederholen: w === "aus" ? "alle" : w === "alle" ? "eins" : "aus" })
    }
}
